// potato_bluetooth/src/bluetooth.cpp
// Thin JNI bridge between Lua and com.turnbased.artillery.potato.war.bluetooth.BluetoothBridge.
//
// The native side is intentionally passive: it only forwards calls to Java and drains a JSON array
// of queued events once per frame. All socket threads and event buffering live in Java, which keeps
// this file free of thread synchronization and lua_State lifetime problems.

#define EXTENSION_NAME PotatoBluetooth
#define LIB_NAME "PotatoBluetooth"
#define MODULE_NAME "potato_bluetooth"

#include <dmsdk/sdk.h>

#include <cassert>

#if defined(DM_PLATFORM_ANDROID)
#include <dmsdk/dlib/android.h>
#endif

#if defined(DM_PLATFORM_ANDROID)

static const char* const JAVA_CLASS = "com/turnbased/artillery/potato/war/bluetooth/BluetoothBridge";

static jclass GetBridgeClass(JNIEnv* env, dmAndroid::ThreadAttacher& thread)
{
    ANativeActivity* activity = thread.GetActivity();
    if (!activity) {
        return 0;
    }
    return dmAndroid::LoadClass(env, activity->clazz, JAVA_CLASS);
}

static void ClearJavaException(JNIEnv* env)
{
    if (env->ExceptionCheck()) {
        env->ExceptionClear();
    }
}

static void CallVoid(const char* method, const char* signature, const char* argument)
{
    dmAndroid::ThreadAttacher thread;
    JNIEnv* env = thread.GetEnv();
    if (!env) {
        return;
    }
    jclass cls = GetBridgeClass(env, thread);
    if (!cls) {
        return;
    }
    jmethodID fn = env->GetStaticMethodID(cls, method, signature);
    if (fn) {
        if (argument) {
            jstring arg = env->NewStringUTF(argument);
            env->CallStaticVoidMethod(cls, fn, arg);
            env->DeleteLocalRef(arg);
        } else {
            env->CallStaticVoidMethod(cls, fn);
        }
        ClearJavaException(env);
    } else {
        ClearJavaException(env);
    }
    env->DeleteLocalRef(cls);
}

static bool CallBool(const char* method)
{
    dmAndroid::ThreadAttacher thread;
    JNIEnv* env = thread.GetEnv();
    if (!env) {
        return false;
    }
    jclass cls = GetBridgeClass(env, thread);
    if (!cls) {
        return false;
    }
    bool result = false;
    jmethodID fn = env->GetStaticMethodID(cls, method, "()Z");
    if (fn) {
        result = env->CallStaticBooleanMethod(cls, fn) == JNI_TRUE;
        ClearJavaException(env);
    } else {
        ClearJavaException(env);
    }
    env->DeleteLocalRef(cls);
    return result;
}

static bool CallSend(const char* data)
{
    dmAndroid::ThreadAttacher thread;
    JNIEnv* env = thread.GetEnv();
    if (!env) {
        return false;
    }
    jclass cls = GetBridgeClass(env, thread);
    if (!cls) {
        return false;
    }
    bool result = false;
    jmethodID fn = env->GetStaticMethodID(cls, "send", "(Ljava/lang/String;)Z");
    if (fn) {
        jstring arg = env->NewStringUTF(data);
        result = env->CallStaticBooleanMethod(cls, fn, arg) == JNI_TRUE;
        env->DeleteLocalRef(arg);
        ClearJavaException(env);
    } else {
        ClearJavaException(env);
    }
    env->DeleteLocalRef(cls);
    return result;
}

static void PushPollResult(lua_State* L)
{
    dmAndroid::ThreadAttacher thread;
    JNIEnv* env = thread.GetEnv();
    if (!env) {
        lua_pushstring(L, "[]");
        return;
    }
    jclass cls = GetBridgeClass(env, thread);
    if (!cls) {
        lua_pushstring(L, "[]");
        return;
    }
    jmethodID fn = env->GetStaticMethodID(cls, "poll", "()Ljava/lang/String;");
    if (!fn) {
        ClearJavaException(env);
        env->DeleteLocalRef(cls);
        lua_pushstring(L, "[]");
        return;
    }
    jstring result = (jstring) env->CallStaticObjectMethod(cls, fn);
    if (result) {
        const char* utf = env->GetStringUTFChars(result, 0);
        lua_pushstring(L, utf ? utf : "[]");
        if (utf) {
            env->ReleaseStringUTFChars(result, utf);
        }
        env->DeleteLocalRef(result);
    } else {
        lua_pushstring(L, "[]");
    }
    ClearJavaException(env);
    env->DeleteLocalRef(cls);
}

static void InitJava()
{
    dmAndroid::ThreadAttacher thread;
    JNIEnv* env = thread.GetEnv();
    if (!env) {
        return;
    }
    ANativeActivity* activity = thread.GetActivity();
    if (!activity) {
        return;
    }
    jclass cls = dmAndroid::LoadClass(env, activity->clazz, JAVA_CLASS);
    if (!cls) {
        return;
    }
    jmethodID fn = env->GetStaticMethodID(cls, "init", "(Landroid/app/Activity;)V");
    if (fn) {
        env->CallStaticVoidMethod(cls, fn, activity->clazz);
        ClearJavaException(env);
    }
    env->DeleteLocalRef(cls);
}

#endif // DM_PLATFORM_ANDROID

// ------------------------------------------------------------------ Lua API

static int LuaAvailable(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 1);
#if defined(DM_PLATFORM_ANDROID)
    lua_pushboolean(L, CallBool("isAvailable"));
#else
    lua_pushboolean(L, 0);
#endif
    return 1;
}

static int LuaEnabled(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 1);
#if defined(DM_PLATFORM_ANDROID)
    lua_pushboolean(L, CallBool("isEnabled"));
#else
    lua_pushboolean(L, 0);
#endif
    return 1;
}

static int LuaRequestPermissions(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 0);
#if defined(DM_PLATFORM_ANDROID)
    CallVoid("requestPermissions", "()V", 0);
#endif
    return 0;
}

static int LuaEnable(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 0);
#if defined(DM_PLATFORM_ANDROID)
    CallVoid("enable", "()V", 0);
#endif
    return 0;
}

static int LuaMakeDiscoverable(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 0);
    (void) L;
    // Nearby Connections needs no discoverable window; kept so the old UI code stays harmless.
    return 0;
}

static void PushStringMethod(lua_State* L, const char* method)
{
#if defined(DM_PLATFORM_ANDROID)
    dmAndroid::ThreadAttacher thread;
    JNIEnv* env = thread.GetEnv();
    if (!env) {
        lua_pushstring(L, "");
        return;
    }
    jclass cls = GetBridgeClass(env, thread);
    if (!cls) {
        lua_pushstring(L, "");
        return;
    }
    jmethodID fn = env->GetStaticMethodID(cls, method, "()Ljava/lang/String;");
    if (!fn) {
        ClearJavaException(env);
        env->DeleteLocalRef(cls);
        lua_pushstring(L, "");
        return;
    }
    jstring result = (jstring) env->CallStaticObjectMethod(cls, fn);
    if (result) {
        const char* utf = env->GetStringUTFChars(result, 0);
        lua_pushstring(L, utf ? utf : "");
        if (utf) {
            env->ReleaseStringUTFChars(result, utf);
        }
        env->DeleteLocalRef(result);
    } else {
        lua_pushstring(L, "");
    }
    ClearJavaException(env);
    env->DeleteLocalRef(cls);
#else
    (void) method;
    lua_pushstring(L, "");
#endif
}

static int LuaLocalName(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 1);
    PushStringMethod(L, "getLocalName");
    return 1;
}

static int LuaHost(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 0);
    const char* name = luaL_optstring(L, 1, "PotatoWar");
#if defined(DM_PLATFORM_ANDROID)
    CallVoid("host", "(Ljava/lang/String;)V", name);
#endif
    return 0;
}

static int LuaDiscover(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 0);
#if defined(DM_PLATFORM_ANDROID)
    CallVoid("discover", "()V", 0);
#endif
    return 0;
}

static int LuaStopDiscovery(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 0);
#if defined(DM_PLATFORM_ANDROID)
    CallVoid("stopDiscovery", "()V", 0);
#endif
    return 0;
}

static int LuaConnect(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 0);
    const char* address = luaL_checkstring(L, 1);
    (void) address;
#if defined(DM_PLATFORM_ANDROID)
    CallVoid("connect", "(Ljava/lang/String;)V", address);
#endif
    return 0;
}

static int LuaSend(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 1);
    const char* data = luaL_checkstring(L, 1);
    (void) data;
#if defined(DM_PLATFORM_ANDROID)
    lua_pushboolean(L, CallSend(data));
#else
    lua_pushboolean(L, 0);
#endif
    return 1;
}

static int LuaClose(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 0);
#if defined(DM_PLATFORM_ANDROID)
    CallVoid("close", "()V", 0);
#endif
    return 0;
}

static int LuaPoll(lua_State* L)
{
    DM_LUA_STACK_CHECK(L, 1);
#if defined(DM_PLATFORM_ANDROID)
    PushPollResult(L);
#else
    lua_pushstring(L, "[]");
#endif
    return 1;
}

static const luaL_reg Module_methods[] = {
    {"available", LuaAvailable},
    {"enabled", LuaEnabled},
    {"request_permissions", LuaRequestPermissions},
    {"enable", LuaEnable},
    {"make_discoverable", LuaMakeDiscoverable},
    {"local_name", LuaLocalName},
    {"host", LuaHost},
    {"discover", LuaDiscover},
    {"stop_discovery", LuaStopDiscovery},
    {"connect", LuaConnect},
    {"send", LuaSend},
    {"close", LuaClose},
    {"poll", LuaPoll},
    {0, 0}
};

static void LuaInit(lua_State* L)
{
    int top = lua_gettop(L);
    luaL_register(L, MODULE_NAME, Module_methods);
    lua_pop(L, 1);
    assert(top == lua_gettop(L));
}

static dmExtension::Result InitializePotatoBluetooth(dmExtension::Params* params)
{
#if defined(DM_PLATFORM_ANDROID)
    InitJava();
#endif
    LuaInit(params->m_L);
    return dmExtension::RESULT_OK;
}

static dmExtension::Result FinalizePotatoBluetooth(dmExtension::Params* params)
{
    (void) params;
#if defined(DM_PLATFORM_ANDROID)
    CallVoid("close", "()V", 0);
#endif
    return dmExtension::RESULT_OK;
}

// This project's Extender SDK uses the legacy eight-argument declaration:
// DM_DECLARE_EXTENSION(symbol, name, app_init, app_final, init, update, on_event, final).
// App init/final, per-frame update and engine events are not needed: the extension is driven
// entirely by Lua calls plus Java's thread-safe event queue.
DM_DECLARE_EXTENSION(PotatoBluetooth, "PotatoBluetooth", 0, 0,
    InitializePotatoBluetooth, 0, 0, FinalizePotatoBluetooth)
