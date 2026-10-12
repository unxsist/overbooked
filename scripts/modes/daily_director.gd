class_name DailyDirector
extends ModeDirector
## Daily Flight: a normal full flight from a date-generated level. Applies the
## day's patience twist, shows a small "DAILY" tag and records the score.


func setup(f: Flight) -> void:
	super.setup(f)
	patience = float(f.lvl.get("patience", 1.0))
	if f.hud and f.hud.phase_label:
		var tag := UiKit.label(tr("DAILY FLIGHT  -  %s") % Modes.short_date(str(f.lvl.get("day", ""))).to_upper(), 18, Color("ffb3c8"), 5, true)
		var box: Node = f.hud.phase_label.get_parent()
		box.add_child(tag)
		box.move_child(tag, 0)
