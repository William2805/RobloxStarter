import bpy

s = bpy.data.scenes["Crystal Elemental | Animated"]
bpy.context.window.scene = s
r = bpy.data.objects["CrystalElementalRig"]
for n, f in [("CombatIdle", 1), ("Attack1", 27), ("Death", 181)]:
    a = bpy.data.actions[n]
    r.animation_data.action = a
    r.animation_data.action_slot = a.slots[0]
    s.frame_set(f)
    bpy.context.view_layer.update()
    print(
        n,
        {
            b: tuple(round(x, 3) for x in r.pose.bones[b].head)
            for b in ["Body", "UpperArm_R", "Forearm_R", "Hand_R", "Thigh_L", "Shin_L", "Foot_L"]
        },
    )
