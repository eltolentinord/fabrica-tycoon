extends RefCounted
## Geometría de los alimentos sin GLB. El origen de cada producto queda en la bandeja.

static func _proc_mat(col: Color, rough: float = 0.65, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.14
	return m


static func build(item_type: String) -> Node3D:
	var known := ["fresa", "pulpa_fria", "helado_clasico", "helado_cubierto", "sundae_deluxe", "cacao", "grano_tostado", "barra_clasica", "bombon_relleno", "caja_lujo"]
	if not (item_type in known):
		return null
	var root := Node3D.new()
	root.name = "Item_" + item_type
	match item_type:
		"fresa":
			# Fresa cónica inconfundible (hombro ancho, punta abajo, semillitas doradas y hojas en estrella).
			var berry_mat := _proc_mat(Color(0.95, 0.16, 0.30), 0.48)
			var berry := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.165; cone.bottom_radius = 0.045; cone.height = 0.25; cone.radial_segments = 10
			cone.material = berry_mat
			berry.mesh = cone; berry.position = Vector3(0.0, 0.145, 0.0)
			root.add_child(berry)
			var shoulder := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.16; sph.height = 0.16; sph.radial_segments = 10; sph.rings = 5
			sph.material = berry_mat
			shoulder.mesh = sph; shoulder.position = Vector3(0.0, 0.24, 0.0)
			root.add_child(shoulder)
			var seed_mat := _proc_mat(Color(1.0, 0.90, 0.36), 0.55)
			for sd in [Vector3(0.11, 0.19, 0.08), Vector3(-0.11, 0.19, 0.08), Vector3(0.0, 0.12, 0.10), Vector3(0.0, 0.20, -0.13)]:
				var sm := MeshInstance3D.new()
				var sbox := SphereMesh.new(); sbox.radius = 0.022; sbox.height = 0.044; sbox.radial_segments = 5; sbox.rings = 3; sbox.material = seed_mat
				sm.mesh = sbox; sm.position = sd
				root.add_child(sm)
			var leaf_mat := _proc_mat(Color(0.18, 0.72, 0.28), 0.74)
			var cap := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.02; cy.bottom_radius = 0.15; cy.height = 0.075; cy.radial_segments = 6
			cy.material = leaf_mat
			cap.mesh = cy; cap.position = Vector3(0.0, 0.31, 0.0)
			root.add_child(cap)
		"pulpa_fria":
			var cup := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.19; cy.bottom_radius = 0.14; cy.height = 0.22; cy.radial_segments = 10
			cy.material = _proc_mat(Color(0.99, 0.62, 0.72), 0.58)
			cup.mesh = cy; cup.position = Vector3(0.0, 0.11, 0.0)
			root.add_child(cup)
			var rim := MeshInstance3D.new()
			var rm := CylinderMesh.new()
			rm.top_radius = 0.21; rm.bottom_radius = 0.21; rm.height = 0.04; rm.radial_segments = 10
			rm.material = _proc_mat(Color(0.98, 0.96, 0.92), 0.72)
			rim.mesh = rm; rim.position = Vector3(0.0, 0.22, 0.0)
			root.add_child(rim)
		"helado_clasico":
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.14; cm.bottom_radius = 0.05; cm.height = 0.18; cm.radial_segments = 10
			cm.material = _proc_mat(Color(0.84, 0.60, 0.30), 0.85)
			cone.mesh = cm; cone.position = Vector3(0.0, 0.09, 0.0)
			root.add_child(cone)
			var scoop := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.16; sp.height = 0.26; sp.radial_segments = 10; sp.rings = 6
			sp.material = _proc_mat(Color(0.99, 0.94, 0.80), 0.62)
			scoop.mesh = sp; scoop.position = Vector3(0.0, 0.23, 0.0)
			root.add_child(scoop)
		"helado_cubierto":
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.14; cm.bottom_radius = 0.05; cm.height = 0.18; cm.radial_segments = 10
			cm.material = _proc_mat(Color(0.84, 0.60, 0.30), 0.85)
			cone.mesh = cm; cone.position = Vector3(0.0, 0.09, 0.0)
			root.add_child(cone)
			var scoop := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.165; sp.height = 0.27; sp.radial_segments = 10; sp.rings = 6
			sp.material = _proc_mat(Color(0.36, 0.19, 0.10), 0.42)
			scoop.mesh = sp; scoop.position = Vector3(0.0, 0.23, 0.0)
			root.add_child(scoop)
			var dip := MeshInstance3D.new()
			var dsp := SphereMesh.new()
			dsp.radius = 0.13; dsp.height = 0.10; dsp.radial_segments = 8; dsp.rings = 4
			dsp.material = _proc_mat(Color(0.98, 0.72, 0.24), 0.50)
			dip.mesh = dsp; dip.position = Vector3(0.0, 0.32, 0.0)
			root.add_child(dip)
		"sundae_deluxe":
			var bowl := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.21; bm.bottom_radius = 0.12; bm.height = 0.16; bm.radial_segments = 10
			bm.material = _proc_mat(Color(0.96, 0.90, 0.99), 0.48)
			bowl.mesh = bm; bowl.position = Vector3(0.0, 0.08, 0.0)
			root.add_child(bowl)
			var sw := MeshInstance3D.new()
			var ss := SphereMesh.new()
			ss.radius = 0.16; ss.height = 0.24; ss.radial_segments = 10; ss.rings = 6
			ss.material = _proc_mat(Color(0.92, 0.46, 0.96), 0.50)
			sw.mesh = ss; sw.position = Vector3(0.0, 0.21, 0.0)
			root.add_child(sw)
			var ch := MeshInstance3D.new()
			var csp := SphereMesh.new()
			csp.radius = 0.065; csp.height = 0.13; csp.radial_segments = 8; csp.rings = 4
			csp.material = _proc_mat(Color(0.96, 0.16, 0.26), 0.35)
			ch.mesh = csp; ch.position = Vector3(0.0, 0.34, 0.0)
			root.add_child(ch)
		"cacao":
			# Mazorca de cacao acanalada con puntas y tallo verde
			var pod_m := _proc_mat(Color(0.76, 0.34, 0.12), 0.58)
			var ridge_m := _proc_mat(Color(0.92, 0.62, 0.18), 0.52)
			var pod := MeshInstance3D.new()
			var sp := SphereMesh.new(); sp.radius = 0.13; sp.height = 0.36; sp.radial_segments = 10; sp.rings = 6; sp.material = pod_m
			pod.mesh = sp; pod.position = Vector3(0.0, 0.15, 0.0); pod.rotation_degrees = Vector3(0.0, 0.0, 72.0)
			root.add_child(pod)
			for ry in [-0.04, 0.04]:
				var rib := MeshInstance3D.new()
				var rsm := SphereMesh.new(); rsm.radius = 0.08; rsm.height = 0.30; rsm.radial_segments = 8; rsm.rings = 5; rsm.material = ridge_m
				rib.mesh = rsm; rib.position = Vector3(0.0, 0.15 + ry, 0.05); rib.rotation_degrees = Vector3(0.0, 0.0, 72.0)
				root.add_child(rib)
			var stem := MeshInstance3D.new()
			var scm := CylinderMesh.new(); scm.top_radius = 0.025; scm.bottom_radius = 0.032; scm.height = 0.10; scm.material = _proc_mat(Color(0.26, 0.56, 0.22), 0.8)
			stem.mesh = scm; stem.position = Vector3(-0.17, 0.22, 0.0); stem.rotation_degrees = Vector3(0.0, 0.0, 72.0)
			root.add_child(stem)
		"grano_tostado":
			# Saco de yute atado con cordón dorado y granos tostados asomando
			var sack_m := _proc_mat(Color(0.70, 0.52, 0.32), 0.86)
			var gold_m := _proc_mat(Color(0.96, 0.78, 0.22), 0.42, 0.45)
			var bean_m := _proc_mat(Color(0.32, 0.16, 0.08), 0.46)
			var body := MeshInstance3D.new()
			var bs := SphereMesh.new(); bs.radius = 0.16; bs.height = 0.24; bs.radial_segments = 10; bs.rings = 6; bs.material = sack_m
			body.mesh = bs; body.position = Vector3(0.0, 0.11, 0.0)
			root.add_child(body)
			var tie := MeshInstance3D.new()
			var tt := TorusMesh.new(); tt.inner_radius = 0.09; tt.outer_radius = 0.12; tt.material = gold_m
			tie.mesh = tt; tie.position = Vector3(0.0, 0.21, 0.0)
			root.add_child(tie)
			for bo in [Vector3(-0.04, 0.25, 0.02), Vector3(0.05, 0.26, -0.02), Vector3(0.0, 0.27, 0.04)]:
				var bean := MeshInstance3D.new()
				var bm := SphereMesh.new(); bm.radius = 0.045; bm.height = 0.07; bm.material = bean_m
				bean.mesh = bm; bean.position = bo
				root.add_child(bean)
		"barra_clasica":
			# Tableta segmentada 3×2 con papel aluminio dorado y fajilla azul real
			var choc_m := _proc_mat(Color(0.34, 0.17, 0.08), 0.38)
			var foil_m := _proc_mat(Color(0.98, 0.82, 0.28), 0.24, 0.72)
			var sleeve_m := _proc_mat(Color(0.16, 0.36, 0.78), 0.52)
			var base := MeshInstance3D.new()
			var bx := BoxMesh.new(); bx.size = Vector3(0.40, 0.06, 0.26); bx.material = choc_m
			base.mesh = bx; base.position = Vector3(0.0, 0.04, 0.0); root.add_child(base)
			for sx in [-0.12, 0.0]:
				for sz in [-0.06, 0.06]:
					var sq := MeshInstance3D.new()
					var sm := BoxMesh.new(); sm.size = Vector3(0.10, 0.045, 0.10); sm.material = choc_m
					sq.mesh = sm; sq.position = Vector3(sx, 0.085, sz); root.add_child(sq)
			var foil := MeshInstance3D.new()
			var fx := BoxMesh.new(); fx.size = Vector3(0.08, 0.075, 0.275); fx.material = foil_m
			foil.mesh = fx; foil.position = Vector3(0.07, 0.055, 0.0); root.add_child(foil)
			var sleeve_wrap := MeshInstance3D.new()
			var wx := BoxMesh.new(); wx.size = Vector3(0.16, 0.085, 0.285); wx.material = sleeve_m
			sleeve_wrap.mesh = wx; sleeve_wrap.position = Vector3(0.14, 0.055, 0.0); root.add_child(sleeve_wrap)
		"bombon_relleno":
			# Bombón gourmet en cápsula plisada oscura con copete y hoja de oro
			var cup_m := _proc_mat(Color(0.32, 0.14, 0.10), 0.72)
			var choc_m := _proc_mat(Color(0.52, 0.24, 0.10), 0.28)
			var gold_m := _proc_mat(Color(0.98, 0.80, 0.22), 0.24, 0.70)
			var cup := MeshInstance3D.new()
			var cy := CylinderMesh.new(); cy.top_radius = 0.16; cy.bottom_radius = 0.12; cy.height = 0.10; cy.radial_segments = 10; cy.material = cup_m
			cup.mesh = cy; cup.position = Vector3(0.0, 0.05, 0.0); root.add_child(cup)
			var truffle := MeshInstance3D.new()
			var sp := SphereMesh.new(); sp.radius = 0.135; sp.height = 0.19; sp.radial_segments = 12; sp.rings = 7; sp.material = choc_m
			truffle.mesh = sp; truffle.position = Vector3(0.0, 0.14, 0.0); root.add_child(truffle)
			var swirl := MeshInstance3D.new()
			var swm := TorusMesh.new(); swm.inner_radius = 0.04; swm.outer_radius = 0.07; swm.material = _proc_mat(Color(0.96, 0.88, 0.74), 0.42)
			swirl.mesh = swm; swirl.position = Vector3(0.0, 0.22, 0.0); root.add_child(swirl)
			var leaf := MeshInstance3D.new()
			var lm := BoxMesh.new(); lm.size = Vector3(0.06, 0.02, 0.05); lm.material = gold_m
			leaf.mesh = lm; leaf.position = Vector3(0.03, 0.25, 0.02); leaf.rotation_degrees = Vector3(12.0, 35.0, 0.0); root.add_child(leaf)
		"caja_lujo":
			# Cofre de regalo aterciopelado con tapa dorada, cintas y lazo doble
			var velvet_m := _proc_mat(Color(0.14, 0.26, 0.58), 0.50)
			var lid_m := _proc_mat(Color(0.66, 0.12, 0.22), 0.44)
			var gold_m := _proc_mat(Color(0.98, 0.80, 0.22), 0.24, 0.68)
			var box := MeshInstance3D.new()
			var bx := BoxMesh.new(); bx.size = Vector3(0.36, 0.14, 0.30); bx.material = velvet_m
			box.mesh = bx; box.position = Vector3(0.0, 0.07, 0.0); root.add_child(box)
			var lid := MeshInstance3D.new()
			var lx := BoxMesh.new(); lx.size = Vector3(0.40, 0.065, 0.34); lx.material = lid_m
			lid.mesh = lx; lid.position = Vector3(0.0, 0.165, 0.0); root.add_child(lid)
			var r1 := MeshInstance3D.new()
			var rx1 := BoxMesh.new(); rx1.size = Vector3(0.415, 0.21, 0.055); rx1.material = gold_m
			r1.mesh = rx1; r1.position = Vector3(0.0, 0.105, 0.0); root.add_child(r1)
			var r2 := MeshInstance3D.new()
			var rx2 := BoxMesh.new(); rx2.size = Vector3(0.055, 0.21, 0.355); rx2.material = gold_m
			r2.mesh = rx2; r2.position = Vector3(0.0, 0.105, 0.0); root.add_child(r2)
			for bsx in [-0.075, 0.075]:
				var loop := MeshInstance3D.new()
				var lt := TorusMesh.new(); lt.inner_radius = 0.03; lt.outer_radius = 0.06; lt.material = gold_m
				loop.mesh = lt; loop.position = Vector3(bsx, 0.23, 0.0); loop.rotation_degrees = Vector3(90.0, 0.0, bsx * 240.0); root.add_child(loop)
	for node in root.get_children():
		if node is MeshInstance3D:
			if node.mesh is TorusMesh:
				node.mesh.rings = 12
				node.mesh.ring_segments = 6
			if node.mesh is SphereMesh:
				node.mesh.radial_segments = mini(10,node.mesh.radial_segments)
				node.mesh.rings = mini(6,node.mesh.rings)
			if node.mesh is CylinderMesh:
				node.mesh.radial_segments = mini(12,node.mesh.radial_segments)
				node.mesh.rings = 0
	return root
