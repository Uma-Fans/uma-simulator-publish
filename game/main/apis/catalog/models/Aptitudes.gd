# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var turf: String
var dirt: String
var sprint: String
var mile: String
var medium: String
var long: String
var frontRunner: String
var paceChaser: String
var lateSurger: String
var endCloser: String


func _init(fields: Dictionary) -> void:
	turf = fields.get("turf")
	dirt = fields.get("dirt")
	sprint = fields.get("sprint")
	mile = fields.get("mile")
	medium = fields.get("medium")
	long = fields.get("long")
	frontRunner = fields.get("frontRunner")
	paceChaser = fields.get("paceChaser")
	lateSurger = fields.get("lateSurger")
	endCloser = fields.get("endCloser")


func to_wire() -> Dictionary:
	return {
		"turf": turf,
		"dirt": dirt,
		"sprint": sprint,
		"mile": mile,
		"medium": medium,
		"long": long,
		"frontRunner": frontRunner,
		"paceChaser": paceChaser,
		"lateSurger": lateSurger,
		"endCloser": endCloser,
	}
