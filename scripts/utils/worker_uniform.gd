class_name WorkerUniform
extends RefCounted
## Reutiliza player.glb (sin modificar el modelo original) con materiales de uniforme
## corporativo compartidos, gorra/mochila del color de rol y variación individual sutil.


static var _mat_cache: Dictionary = {}

const SKIN_VARIANTS := [
	Color(0.95, 0.78, 0.65),
	Color(0.87, 0.67, 0.52),
	Color(0.73, 0.51, 0.37),
	Color(0.98, 0.84, 0.72),
]
const HAIR_VARIANTS := [
	Color(0.18, 0.12, 0.09),
	Color(0.32, 0.20, 0.12),
	Color(0.50, 0.34, 0.18),
	Color(0.14, 0.14, 0.16),
]


static func _get_shared_mat(col: Color, rough: float = 0.76, metal: float = 0.05) -> StandardMaterial3D:
	var key: String = "%s|%.2f|%.2f" % [col.to_html(false), rough, metal]
	var existing: StandardMaterial3D = _mat_cache.get(key) as StandardMaterial3D
	if existing != null:
		return existing
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.16
	_mat_cache[key] = m
	return m


static func get_branch_shirt_color(branch_id: String) -> Color:
	match branch_id:
		"donuts_2":
			return Color(0.69, 0.23, 0.42) # Uniforme frambuesa heladería
		"donuts_3":
			return Color(0.11, 0.22, 0.44) # Uniforme azul real chocolatería
		_:
			return Color(0.12, 0.42, 0.49) # Uniforme verde-petróleo donutería


static func create_employee_model(role_color: Color, role_name: String, branch_id: String) -> Node3D:
	var model := GameState.model("res://assets/models/player.glb")
	if not model:
		return null
	apply_uniform(model, role_color, role_name, branch_id)
	return model


static func apply_uniform(model: Node3D, role_color: Color, role_name: String, branch_id: String) -> void:
	if model == null:
		return
	var shirt: Color = get_branch_shirt_color(branch_id)
	var shirt_dark: Color = shirt.darkened(0.20)
	var pants: Color = Color(0.15, 0.20, 0.27)
	var pants_dark: Color = Color(0.10, 0.14, 0.20)
	var vest_trim: Color = Color(0.95, 0.96, 0.98)
	var inner_collar: Color = Color(0.84, 0.89, 0.94)
	var boots: Color = Color(0.15, 0.16, 0.19)
	var sole: Color = Color(0.08, 0.09, 0.11)
	var gloves: Color = Color(0.24, 0.29, 0.35)
	var accent: Color = role_color.lerp(Color(0.96, 0.98, 1.0), 0.10)
	var accent_dark: Color = accent.darkened(0.22)
	var h: int = absi(role_name.hash())
	var skin_col: Color = SKIN_VARIANTS[h % SKIN_VARIANTS.size()]
	var hair_col: Color = HAIR_VARIANTS[(h >> 2) % HAIR_VARIANTS.size()]

	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in range(mi.mesh.get_surface_count()):
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			var mname: String = src.resource_name
			match mname:
				"JacketOrange":
					mi.set_surface_override_material(i, _get_shared_mat(shirt, 0.72, 0.05))
				"JacketOrangeDark":
					mi.set_surface_override_material(i, _get_shared_mat(shirt_dark, 0.76, 0.05))
				"JacketGrey":
					mi.set_surface_override_material(i, _get_shared_mat(vest_trim, 0.68, 0.04))
				"InnerGrey":
					mi.set_surface_override_material(i, _get_shared_mat(inner_collar, 0.76, 0.02))
				"PantsGrey":
					mi.set_surface_override_material(i, _get_shared_mat(pants, 0.84, 0.02))
				"PatchKhaki":
					mi.set_surface_override_material(i, _get_shared_mat(pants_dark, 0.86, 0.02))
				"BootBrown":
					mi.set_surface_override_material(i, _get_shared_mat(boots, 0.66, 0.08))
				"BootSole":
					mi.set_surface_override_material(i, _get_shared_mat(sole, 0.90, 0.02))
				"GloveTaupe":
					mi.set_surface_override_material(i, _get_shared_mat(gloves, 0.78, 0.04))
				"BeanieBlue":
					mi.set_surface_override_material(i, _get_shared_mat(accent, 0.70, 0.04))
				"BeanieCuff":
					mi.set_surface_override_material(i, _get_shared_mat(vest_trim, 0.68, 0.04))
				"BackpackTan":
					mi.set_surface_override_material(i, _get_shared_mat(accent_dark, 0.76, 0.06))
				"BackpackStrap":
					mi.set_surface_override_material(i, _get_shared_mat(vest_trim, 0.68, 0.04))
				"Skin":
					mi.set_surface_override_material(i, _get_shared_mat(skin_col, 0.78, 0.02))
				"Hair":
					mi.set_surface_override_material(i, _get_shared_mat(hair_col, 0.86, 0.02))


static func inject_missing_rest_tracks(model_root: Node, anim_player: AnimationPlayer, target_anims: Array[String]) -> void:
	if model_root == null or anim_player == null:
		return
	var skels := model_root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var skeleton := skels[0] as Skeleton3D
	var all_tracks: Dictionary = {}
	for aname in anim_player.get_animation_list():
		var anim: Animation = anim_player.get_animation(aname)
		for ti in range(anim.get_track_count()):
			var tp: NodePath = anim.track_get_path(ti)
			var tt: int = anim.track_get_type(ti)
			if tt in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				all_tracks["%d|%s" % [tt, str(tp)]] = [tt, tp]
	for qname in target_anims:
		var resolved := ""
		if anim_player.has_animation(qname):
			resolved = qname
		else:
			for an in anim_player.get_animation_list():
				if an.get_basename() == qname or an.ends_with(qname) or qname in an:
					resolved = an
					break
		if resolved == "":
			continue
		var tgt_anim: Animation = anim_player.get_animation(resolved)
		var existing: Dictionary = {}
		for ti in range(tgt_anim.get_track_count()):
			existing["%d|%s" % [tgt_anim.track_get_type(ti), str(tgt_anim.track_get_path(ti))]] = true
		for key in all_tracks.keys():
			if existing.has(key):
				continue
			var entry: Array = all_tracks[key]
			var tt: int = entry[0]
			var tp: NodePath = entry[1]
			var bone_name: String = str(tp.get_subname(0)) if tp.get_subname_count() > 0 else ""
			var bidx: int = skeleton.find_bone(bone_name)
			if bidx < 0:
				continue
			var rest: Transform3D = skeleton.get_bone_rest(bidx)
			var new_ti: int = tgt_anim.add_track(tt)
			tgt_anim.track_set_path(new_ti, tp)
			var end_t: float = maxf(0.1, tgt_anim.length)
			if tt == Animation.TYPE_POSITION_3D:
				tgt_anim.position_track_insert_key(new_ti, 0.0, rest.origin)
				tgt_anim.position_track_insert_key(new_ti, end_t, rest.origin)
			elif tt == Animation.TYPE_ROTATION_3D:
				var q: Quaternion = rest.basis.get_rotation_quaternion()
				tgt_anim.rotation_track_insert_key(new_ti, 0.0, q)
				tgt_anim.rotation_track_insert_key(new_ti, end_t, q)
			elif tt == Animation.TYPE_SCALE_3D:
				var sc: Vector3 = rest.basis.get_scale()
				tgt_anim.scale_track_insert_key(new_ti, 0.0, sc)
				tgt_anim.scale_track_insert_key(new_ti, end_t, sc)



## Se monta sobre el hueso del modelo, sin modificar el GLB compartido.
static func dress_chef(model: Node3D, rig: Skeleton3D) -> void:
	var ribbon: String = {"donuts_1":"e32c55","donuts_2":"0994bb","donuts_3":"ac1940"}[GameState.current_branch_id]
	var swatches := {
		"JacketOrange":"fff5d6","JacketOrangeDark":"e1c6a8","JacketGrey":ribbon,
		"InnerGrey":ribbon,"PantsGrey":"333051","PatchKhaki":"51385c",
		"GloveTaupe":"fff1c8","BeanieBlue":"fff9e9","BeanieCuff":ribbon,
		"BackpackTan":ribbon,"BackpackStrap":"532c41"
	}
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh: continue
		for surface in mesh.mesh.get_surface_count():
			var mat: Material = mesh.mesh.surface_get_material(surface)
			if mat and swatches.has(mat.resource_name):
				mesh.set_surface_override_material(surface,_get_shared_mat(Color(swatches[mat.resource_name])))
	if rig.find_bone("head") < 0: return
	var pin := BoneAttachment3D.new()
	pin.name = "Gorro"
	rig.add_child(pin)
	pin.bone_name = "head"
	var hat := preload("res://scripts/city/model.gd").new()
	hat.tube(Vector3(0,0.376,0),0.245,0.204,"fff5d9",1.11)
	hat.tube(Vector3(0,0.34,0),0.264,0.078,ribbon,1.028)
	for i in 5:
		var phase := i * TAU / 5
		hat.ball(Vector3(cos(phase)*0.165,0.537,sin(phase)*0.165),Vector3(0.426,0.389,0.436),"fffdf4")
	hat.ball(Vector3(0,0.624,0),Vector3(0.451,0.309,0.431),"ffffff")
	hat.ball(Vector3(0,0.341,0.271),Vector3(0.107,0.107,0.024),"ffcb3a")
	hat.build(pin,"Toque")
