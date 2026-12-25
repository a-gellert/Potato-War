components {
  id: "depot"
  component: "/main/entities/depot/depot.script"
}
embedded_components {
  id: "ring"
  type: "sprite"
  data: "default_animation: \"team_ring_red\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/main/assets/game.atlas\"\n"
  "}\n"
  ""
  position {
    x: 3.0
    y: -15.0
    z: -0.015
  }
  scale {
    x: 0.75
    y: 0.3
  }
}
embedded_components {
  id: "crate_left"
  type: "sprite"
  data: "default_animation: \"box\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/main/assets/game.atlas\"\n"
  "}\n"
  ""
  position {
    x: -17.0
    y: -2.0
    z: 0.0
  }
  scale {
    x: 0.82
    y: 0.82
  }
}
embedded_components {
  id: "crate_right"
  type: "sprite"
  data: "default_animation: \"box\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/main/assets/game.atlas\"\n"
  "}\n"
  ""
  position {
    x: 9.0
    y: -2.0
    z: 0.01
  }
  scale {
    x: 0.82
    y: 0.82
  }
}
embedded_components {
  id: "crate_top"
  type: "sprite"
  data: "default_animation: \"box\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/main/assets/game.atlas\"\n"
  "}\n"
  ""
  position {
    x: -4.0
    y: 23.0
    z: 0.02
  }
  scale {
    x: 0.82
    y: 0.82
  }
}
embedded_components {
  id: "barrel"
  type: "sprite"
  data: "default_animation: \"tnt_barrel\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/main/assets/game.atlas\"\n"
  "}\n"
  ""
  position {
    x: 30.0
    y: -1.0
    z: 0.03
  }
  scale {
    x: 0.75
    y: 0.75
  }
}
embedded_components {
  id: "marker"
  type: "sprite"
  data: "default_animation: \"target\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/main/assets/game.atlas\"\n"
  "}\n"
  ""
  position {
    x: 0.0
    y: 70.0
    z: 0.1
  }
  scale {
    x: 0.4
    y: 0.4
  }
}
embedded_components {
  id: "hp_bg"
  type: "sprite"
  data: "default_animation: \"hp_frame\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/main/assets/game.atlas\"\n"
  "}\n"
  ""
  position {
    x: 0.0
    y: 46.0
    z: 0.08
  }
  scale {
    x: 1.1
    y: 0.72
  }
}
embedded_components {
  id: "hp_fill"
  type: "sprite"
  data: "default_animation: \"white_pixel\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/main/assets/game.atlas\"\n"
  "}\n"
  ""
  position {
    x: 0.0
    y: 46.0
    z: 0.09
  }
  scale {
    x: 3.3
    y: 0.4
  }
}
embedded_components {
  id: "hp_text"
  type: "label"
  data: "size { x: 160.0 y: 24.0 }\n"
  "color { x: 1.0 y: 1.0 z: 1.0 w: 1.0 }\n"
  "outline { x: 0.05 y: 0.08 z: 0.12 w: 1.0 }\n"
  "shadow { x: 0.0 y: 0.0 z: 0.0 w: 0.0 }\n"
  "leading: 1.0\n"
  "tracking: 0.0\n"
  "pivot: PIVOT_CENTER\n"
  "blend_mode: BLEND_MODE_ALPHA\n"
  "line_break: false\n"
  "text: \"100/100\"\n"
  "font: \"/main/assets/game.font\"\n"
  "material: \"/builtins/fonts/label-df.material\"\n"
  position {
    y: 46.0
    z: 0.11
  }
  scale {
    x: 0.23
    y: 0.23
  }
}
