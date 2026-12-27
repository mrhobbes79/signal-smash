class_name ProceduralMesh
extends RefCounted
## Utility class for creating low-poly 3D meshes procedurally.
## All meshes use flat shading for the low-poly aesthetic.

static func create_box(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = MeshKit.bevel_box(size)
	_dress(mesh_instance, color, size)
	return mesh_instance

static func create_cylinder(radius: float, height: float, segments: int, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	mesh_instance.mesh = mesh
	_dress(mesh_instance, color, mesh.get_aabb().size)
	return mesh_instance

static func create_cone(radius: float, height: float, segments: int, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.01
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	mesh_instance.mesh = mesh
	_dress(mesh_instance, color, mesh.get_aabb().size)
	return mesh_instance

static func create_sphere(radius: float, segments: int, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = segments / 2
	mesh_instance.mesh = mesh
	_dress(mesh_instance, color, mesh.get_aabb().size)
	return mesh_instance

static func create_capsule(radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 2
	mesh_instance.mesh = mesh
	_dress(mesh_instance, color, mesh.get_aabb().size)
	return mesh_instance

static func create_platform(width: float, depth: float, height: float, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = MeshKit.bevel_box(Vector3(width, height, depth))
	_dress(mesh_instance, color, Vector3(width, height, depth))
	return mesh_instance

## Flat glowing shape for combat effects: triangle list with one color per vertex, seen from both sides
static func create_effect(vertices: PackedVector3Array, colors: PackedColorArray) -> MeshInstance3D:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.material_override = mat
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_instance

## Every prop in the game passes through here: one shared material, and the look travels as instance data.
## Very bright colors stay self-lit, as before.
static func _dress(mesh_instance: MeshInstance3D, color: Color, size: Vector3) -> void:
	mesh_instance.visible = color.a > 0.5  # The smog and mist sheets of the arenas: real haze replaces them
	var layer: int = Surfaces.guess(color, size)
	var glow: float = 0.55 if color.v > 0.9 and color.s > 0.5 and size.length() < 1.2 else 0.0
	Surfaces.dress(mesh_instance, color, layer, 0.6 if layer == MeshKit.METAL else 0.0, 0.4, glow)
