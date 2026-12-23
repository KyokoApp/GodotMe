"""Add temporary test markers to the isolated browser-test export only."""
from pathlib import Path
import sys
p = Path(sys.argv[1]) / 'game/characters/Player.gd'
s = p.read_text().replace('extends CharacterBody3D\n', 'extends CharacterBody3D\nvar _webtest_wait_ready := false\n')
replacements = {
    '\tmove_and_slide()\n': '\tmove_and_slide()\n\tfor k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:\n\t\tif Input.is_key_pressed(k) and Vector2(velocity.x, velocity.z).length() > 0.1:\n\t\t\tprint("WEBTEST_MOVE_", k)\n\tif _webtest_wait_ready and _sword_time <= 0 and _shot_timer <= 0 and (not is_instance_valid(_zhao) or not _zhao._native_action) and is_on_floor():\n\t\t_webtest_wait_ready = false\n\t\tprint("WEBTEST_READY")\n',
    '\t\t\t\tbegin_spear_charge()\n': '\t\t\t\tprint("WEBTEST_F_CHARGE_", begin_spear_charge())\n',
    '\t\t\t\trelease_spear_charge()\n\t\t\tget_viewport()': '\t\t\t\trelease_spear_charge()\n\t\t\t\tprint("WEBTEST_F_RELEASE_", not _charging)\n\t\t\t\t_webtest_wait_ready = true\n\t\t\tget_viewport()',
    '\t\t\t\tselect_skill(0)\n': '\t\t\t\tselect_skill(0)\n\t\t\t\tprint("WEBTEST_SKILL_", selected_skill)\n',
    '\t\t\t\tselect_skill(1)\n': '\t\t\t\tselect_skill(1)\n\t\t\t\tprint("WEBTEST_SKILL_", selected_skill)\n',
    '\t\t\telif key.keycode == KEY_Q:\n\t\t\t\trequest_sword_attack()\n': '\t\t\telif key.keycode == KEY_Q:\n\t\t\t\tprint("WEBTEST_Q_", request_sword_attack())\n\t\t\t\t_webtest_wait_ready = true\n',
    '\torb.call("launch", launch_direction, self)\n': '\torb.call("launch", launch_direction, self)\n\tprint("WEBTEST_PROJECTILE_", _shot_skill)\n',
}
for a, b in replacements.items():
    assert s.count(a) == 1, (a, s.count(a))
    s = s.replace(a, b)
p.write_text(s)
p = Path(sys.argv[1]) / 'game/characters/ZhaoVisual.gd'
s = p.read_text(); assert s.count('\tset_sword_visible(true)\n\treturn true\n') == 1
p.write_text(s.replace('\tset_sword_visible(true)\n\treturn true\n', '\tset_sword_visible(true)\n\tprint("WEBTEST_ZHAO_OK")\n\treturn true\n'))
