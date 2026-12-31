class_name CargoData
extends CardData

enum Special { NONE, ILLEGAL, HOLOTABLE, COMPARTMENT }

@export var special := Special.NONE
@export var destination := ""
@export var sell := 0
@export var fame := 0
@export var rep := ""
