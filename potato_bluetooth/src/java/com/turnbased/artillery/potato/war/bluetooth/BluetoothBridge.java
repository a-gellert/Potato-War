package com.turnbased.artillery.potato.war.bluetooth;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.os.Build;
import android.util.Log;

import com.google.android.gms.common.ConnectionResult;
import com.google.android.gms.common.GoogleApiAvailability;
import com.google.android.gms.nearby.Nearby;
import com.google.android.gms.nearby.connection.AdvertisingOptions;
import com.google.android.gms.nearby.connection.ConnectionInfo;
import com.google.android.gms.nearby.connection.ConnectionLifecycleCallback;
import com.google.android.gms.nearby.connection.ConnectionResolution;
import com.google.android.gms.nearby.connection.ConnectionsClient;
import com.google.android.gms.nearby.connection.DiscoveredEndpointInfo;
import com.google.android.gms.nearby.connection.DiscoveryOptions;
import com.google.android.gms.nearby.connection.EndpointDiscoveryCallback;
import com.google.android.gms.nearby.connection.Payload;
import com.google.android.gms.nearby.connection.PayloadCallback;
import com.google.android.gms.nearby.connection.PayloadTransferUpdate;
import com.google.android.gms.nearby.connection.Strategy;
import com.google.android.gms.tasks.OnFailureListener;
import com.google.android.gms.tasks.Task;

import org.json.JSONArray;
import org.json.JSONObject;

import java.nio.charset.StandardCharsets;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentLinkedQueue;

/**
 * Local multiplayer transport backed by Google Nearby Connections.
 *
 * The class name and package are kept from the first Bluetooth Classic prototype so the native
 * bridge, extension folder and Lua module names stay stable. Nearby handles discovery and the
 * connection itself over Bluetooth and/or Wi-Fi, so there is no pairing, no discoverable mode and
 * no manual address entry.
 *
 * The Java side has no callbacks into native code: notifications are appended to a thread-safe
 * queue and drained by {@link #poll()} which Lua calls once per frame. Payloads are plain UTF-8
 * JSON strings (the connection layer already preserves message boundaries).
 */
public final class BluetoothBridge {
    private static final String TAG = "PotatoNearby";
    private static final String SERVICE_ID = "com.turnbased.artillery.potato.war";
    private static final Strategy STRATEGY = Strategy.P2P_POINT_TO_POINT;

    private static final ConcurrentLinkedQueue<String> EVENTS = new ConcurrentLinkedQueue<String>();
    private static final Map<String, String> PEER_NAMES = new ConcurrentHashMap<String, String>();

    private static volatile Activity activity;
    private static volatile ConnectionsClient client;
    private static volatile String connectedEndpointId;
    private static volatile String localName;

    private BluetoothBridge() {
    }

    /** Called once from the C++ extension after the Android activity exists. */
    public static void init(Activity gameActivity) {
        activity = gameActivity;
    }

    // ------------------------------------------------------------------ queries

    public static boolean isAvailable() {
        Activity a = activity;
        if (a == null) {
            return false;
        }
        try {
            return GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(a) == ConnectionResult.SUCCESS;
        } catch (Throwable t) {
            return false;
        }
    }

    public static boolean isEnabled() {
        return isAvailable();
    }

    public static String getLocalName() {
        if (localName == null) {
            String model = Build.MODEL;
            if (model == null || model.length() == 0) {
                model = "Phone";
            }
            localName = model + " " + (1000 + (int) (Math.random() * 9000));
        }
        return localName;
    }

    public static void requestPermissions() {
        final Activity a = activity;
        if (a == null) {
            emitError("no_activity", "Extension was not initialized");
            return;
        }
        final String[] permissions;
        if (Build.VERSION.SDK_INT >= 33) {
            permissions = new String[] {
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.BLUETOOTH_ADVERTISE,
                Manifest.permission.NEARBY_WIFI_DEVICES
            };
        } else if (Build.VERSION.SDK_INT >= 31) {
            permissions = new String[] {
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.BLUETOOTH_ADVERTISE
            };
        } else {
            permissions = new String[] { Manifest.permission.ACCESS_FINE_LOCATION };
        }
        a.runOnUiThread(new Runnable() {
            @Override
            public void run() {
                try {
                    a.requestPermissions(permissions, 4711);
                } catch (Throwable t) {
                    emitError("permission_request", String.valueOf(t.getMessage()));
                }
            }
        });
    }

    // Kept for API compatibility with the previous transport. Nearby needs no discoverable mode.
    public static void enable() {
    }

    public static void makeDiscoverable(int seconds) {
    }

    // ------------------------------------------------------------------ host / join

    public static void host(String name) {
        if (!ensureReady()) {
            return;
        }
        closeInternal(false);
        String advertised = (name == null || name.length() == 0) ? getLocalName() : name;
        localName = advertised;
        try {
            AdvertisingOptions options = new AdvertisingOptions.Builder()
                .setStrategy(STRATEGY)
                .build();
            Task<Void> task = client.startAdvertising(advertised, SERVICE_ID, CONNECTION_CALLBACK, options);
            watch(task, "advertise");
            emitState("listening");
        } catch (Throwable t) {
            emitError("host", String.valueOf(t.getMessage()));
        }
    }

    public static void discover() {
        if (!ensureReady()) {
            return;
        }
        closeInternal(false);
        try {
            DiscoveryOptions options = new DiscoveryOptions.Builder()
                .setStrategy(STRATEGY)
                .build();
            Task<Void> task = client.startDiscovery(SERVICE_ID, DISCOVERY_CALLBACK, options);
            watch(task, "discovery");
            emitState("discovering");
        } catch (Throwable t) {
            emitError("discovery", String.valueOf(t.getMessage()));
        }
    }

    public static void connect(String endpointId) {
        if (endpointId == null || endpointId.length() == 0) {
            emitError("address", "Empty endpoint id");
            return;
        }
        if (!ensureReady()) {
            return;
        }
        closeInternal(false);
        try {
            Task<Void> task = client.requestConnection(getLocalName(), endpointId, CONNECTION_CALLBACK);
            watch(task, "connect");
            emitState("connecting");
        } catch (Throwable t) {
            emitError("connect", String.valueOf(t.getMessage()));
        }
    }

    public static boolean send(String data) {
        ConnectionsClient c = client;
        String endpointId = connectedEndpointId;
        if (c == null || endpointId == null || data == null) {
            return false;
        }
        try {
            Payload payload = Payload.fromBytes(data.getBytes(StandardCharsets.UTF_8));
            watch(c.sendPayload(endpointId, payload), "send");
            return true;
        } catch (Throwable t) {
            emitError("send", String.valueOf(t.getMessage()));
            return false;
        }
    }

    public static void stopDiscovery() {
        try {
            ConnectionsClient c = client;
            if (c != null) {
                c.stopDiscovery();
            }
        } catch (Throwable ignored) {
        }
        emitState("discovery_done");
    }

    public static void close() {
        closeInternal(true);
    }

    // ------------------------------------------------------------------ event queue

    /** Drains all queued notifications as a JSON array string. */
    public static String poll() {
        JSONArray array = new JSONArray();
        String raw;
        while ((raw = EVENTS.poll()) != null) {
            try {
                array.put(new JSONObject(raw));
            } catch (Throwable ignored) {
                // never let a malformed internal event break the poll loop
            }
        }
        return array.toString();
    }

    // ------------------------------------------------------------------ Nearby callbacks

    private static final ConnectionLifecycleCallback CONNECTION_CALLBACK = new ConnectionLifecycleCallback() {
        @Override
        public void onConnectionInitiated(String endpointId, ConnectionInfo info) {
            PEER_NAMES.put(endpointId, info.getEndpointName());
            String current = connectedEndpointId;
            if (current != null && !current.equals(endpointId)) {
                // One duel at a time: politely refuse a second incoming phone.
                try {
                    client.rejectConnection(endpointId);
                } catch (Throwable ignored) {
                }
                return;
            }
            try {
                watch(client.acceptConnection(endpointId, PAYLOAD_CALLBACK), "accept");
                emitState("connecting");
            } catch (Throwable t) {
                emitError("accept", String.valueOf(t.getMessage()));
            }
        }

        @Override
        public void onConnectionResult(String endpointId, ConnectionResolution resolution) {
            if (resolution.getStatus().isSuccess()) {
                connectedEndpointId = endpointId;
                try {
                    client.stopAdvertising();
                    client.stopDiscovery();
                } catch (Throwable ignored) {
                }
                String name = PEER_NAMES.get(endpointId);
                emitConnected(name == null ? "" : name, endpointId);
            } else {
                emitError("connect", resolution.getStatus().getStatusMessage());
            }
        }

        @Override
        public void onDisconnected(String endpointId) {
            if (endpointId.equals(connectedEndpointId)) {
                connectedEndpointId = null;
                emitDisconnected();
            }
        }
    };

    private static final EndpointDiscoveryCallback DISCOVERY_CALLBACK = new EndpointDiscoveryCallback() {
        @Override
        public void onEndpointFound(String endpointId, DiscoveredEndpointInfo info) {
            emitDevice(info.getEndpointName(), endpointId);
        }

        @Override
        public void onEndpointLost(String endpointId) {
            // The list simply keeps the last known entry; a stale tap produces a connect error.
        }
    };

    private static final PayloadCallback PAYLOAD_CALLBACK = new PayloadCallback() {
        @Override
        public void onPayloadReceived(String endpointId, Payload payload) {
            if (payload.getType() != Payload.Type.BYTES) {
                return;
            }
            try {
                byte[] bytes = payload.asBytes();
                if (bytes != null) {
                    emitMessage(new String(bytes, StandardCharsets.UTF_8));
                }
            } catch (Throwable t) {
                Log.d(TAG, "payload error: " + t.getMessage());
            }
        }

        @Override
        public void onPayloadTransferUpdate(String endpointId, PayloadTransferUpdate update) {
            // Small byte payloads always complete immediately; nothing to do.
        }
    };

    // ------------------------------------------------------------------ internals

    private static ConnectionsClient ensureClient() {
        if (client == null && activity != null) {
            client = Nearby.getConnectionsClient(activity);
        }
        return client;
    }

    private static boolean ensureReady() {
        if (!isAvailable()) {
            emitError("unavailable", "Google Play Services is not available");
            return false;
        }
        if (!hasRequiredPermissions()) {
            emitError("permission", "Nearby devices permission is required");
            return false;
        }
        ensureClient();
        return client != null;
    }

    private static boolean hasRequiredPermissions() {
        if (Build.VERSION.SDK_INT >= 33) {
            return hasPermission(Manifest.permission.BLUETOOTH_SCAN)
                && hasPermission(Manifest.permission.BLUETOOTH_CONNECT)
                && hasPermission(Manifest.permission.BLUETOOTH_ADVERTISE)
                && hasPermission(Manifest.permission.NEARBY_WIFI_DEVICES);
        } else if (Build.VERSION.SDK_INT >= 31) {
            return hasPermission(Manifest.permission.BLUETOOTH_SCAN)
                && hasPermission(Manifest.permission.BLUETOOTH_CONNECT)
                && hasPermission(Manifest.permission.BLUETOOTH_ADVERTISE);
        }
        return hasPermission(Manifest.permission.ACCESS_FINE_LOCATION);
    }

    private static boolean hasPermission(String permission) {
        Activity a = activity;
        if (a == null || Build.VERSION.SDK_INT < 23) {
            return true;
        }
        try {
            return a.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED;
        } catch (Throwable t) {
            return true;
        }
    }

    private static void closeInternal(boolean notify) {
        try {
            ConnectionsClient c = client;
            if (c != null) {
                c.stopAdvertising();
                c.stopDiscovery();
                String endpointId = connectedEndpointId;
                if (endpointId != null) {
                    c.disconnectFromEndpoint(endpointId);
                }
            }
        } catch (Throwable ignored) {
        }
        connectedEndpointId = null;
        PEER_NAMES.clear();
        if (notify) {
            emitState("closed");
        }
    }

    private static void watch(Task<Void> task, final String what) {
        if (task == null) {
            return;
        }
        task.addOnFailureListener(new OnFailureListener() {
            @Override
            public void onFailure(Exception e) {
                emitError(what, String.valueOf(e.getMessage()));
            }
        });
    }

    private static void emitState(String state) {
        JSONObject o = new JSONObject();
        try {
            o.put("type", "state");
            o.put("state", state);
        } catch (Throwable ignored) {
        }
        EVENTS.add(o.toString());
    }

    private static void emitError(String code, String message) {
        JSONObject o = new JSONObject();
        try {
            o.put("type", "error");
            o.put("code", code);
            o.put("message", message == null ? "" : message);
        } catch (Throwable ignored) {
        }
        EVENTS.add(o.toString());
    }

    private static void emitDevice(String name, String endpointId) {
        JSONObject o = new JSONObject();
        try {
            o.put("type", "device");
            o.put("name", name == null ? "" : name);
            o.put("address", endpointId);
            o.put("bonded", false);
            o.put("major", 512); // treat nearby endpoints as phones for sorting
        } catch (Throwable ignored) {
        }
        EVENTS.add(o.toString());
    }

    private static void emitConnected(String name, String endpointId) {
        JSONObject o = new JSONObject();
        try {
            o.put("type", "connected");
            o.put("name", name == null ? "" : name);
            o.put("address", endpointId);
        } catch (Throwable ignored) {
        }
        EVENTS.add(o.toString());
    }

    private static void emitDisconnected() {
        JSONObject o = new JSONObject();
        try {
            o.put("type", "disconnected");
        } catch (Throwable ignored) {
        }
        EVENTS.add(o.toString());
    }

    private static void emitMessage(String data) {
        JSONObject o = new JSONObject();
        try {
            o.put("type", "message");
            o.put("data", data);
        } catch (Throwable ignored) {
        }
        EVENTS.add(o.toString());
    }
}
