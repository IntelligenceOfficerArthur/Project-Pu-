class_name Group
extends RefCounted
## A body of people (the army command, your intelligence officers, the press...)
## represented by ONE named commander, a full Character with traits and a
## dossier, plus background members who are names only, with no traits or
## attributes. Group types are defined in data/groups.json.

var id: String = ""
var type_id: String = ""           ## id in data/groups.json
var country_id: String = ""
var name: String = ""
var commander_id: String = ""
## Background members: display names with rank, e.g. "Captain Valar Dorberal".
var member_names: Array[String] = []


func size() -> int:
    return member_names.size() + (1 if commander_id != "" else 0)


func to_dict() -> Dictionary:
    return {
        "id": id, "type": type_id, "country_id": country_id, "name": name,
        "commander_id": commander_id, "members": member_names.duplicate(),
    }


static func from_dict(d: Dictionary) -> Group:
    var g := Group.new()
    g.id = str(d.get("id", ""))
    g.type_id = str(d.get("type", ""))
    g.country_id = str(d.get("country_id", ""))
    g.name = str(d.get("name", ""))
    g.commander_id = str(d.get("commander_id", ""))
    for m in d.get("members", []):
        g.member_names.append(str(m))
    return g
