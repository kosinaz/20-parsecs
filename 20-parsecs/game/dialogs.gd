## Every popup window. Shows information and reports the player's choice.
class_name Dialogs
extends CanvasLayer

## An encounter result was acknowledged.
signal encounter_closed
signal bounty_attack_chosen
signal bounty_talk_chosen
signal bounty_kill_chosen
signal bounty_capture_chosen
signal join_chosen
signal replacement_chosen(slot: CardSlot)
signal replacement_cancelled
signal service_chosen(service: String)
signal offer_dismissed
signal smuggling_resolved

const SERVICES: Array[String] = ["Anu", "All", "Nad", "Nwa", "Ana", "Jom"]

var _choices: Array[Dictionary] = []
var _offered_service := ""
var _replace := Panel.new()
var _replace_list := VBoxContainer.new()


func _ready() -> void:
	add_to_group(&"help_dialog")
	_on_press("Intro/Window/VBoxContainer/IntoOk", %Intro.hide)
	_on_press("Help/Window/VBoxContainer/HelpOk", %Help.hide)
	_on_press("End/Window/VBoxContainer/Restart", func() -> void: get_tree().reload_current_scene())
	_close_with("Alert/Window/VBoxContainer/AlertButton", %Alert, encounter_closed)
	_close_with("ContactAlert/Window/VBoxContainer/ContactAlertButton", %ContactAlert, encounter_closed)
	_close_with("JobAlert/Window/VBoxContainer/JobAlertButton", %JobAlert, encounter_closed)
	_close_with("ContactPrompt/Window/VBoxContainer/Attack", %ContactPrompt, bounty_attack_chosen)
	_close_with("ContactPrompt/Window/VBoxContainer/Encounter", %ContactPrompt, bounty_talk_chosen)
	_close_with("ContactPrompt2/Window/VBoxContainer/KillBounty", %ContactPrompt2, bounty_kill_chosen)
	_close_with("ContactPrompt2/Window/VBoxContainer/CaptureBounty", %ContactPrompt2, bounty_capture_chosen)
	_close_with("CrewPrompt/Window/VBoxContainer/Join", %CrewPrompt, join_chosen)
	_close_with("CrewPrompt/Window/VBoxContainer/Dismiss", %CrewPrompt, offer_dismissed)
	%Hire.pressed.connect(_on_service_pressed)
	%FailedSell.pressed.connect(_on_smuggling_choice.bind(0))
	%FailedSell2.pressed.connect(_on_smuggling_choice.bind(1))
	_build_replace_popup()
	%Intro.show()


## Called through the "help_dialog" group by every card's "?" button.
func open(text: String) -> void:
	%HelpLabel.text = text
	%Help.show()


func show_victory(turns: int) -> void:
	%WonTurns.text = str(turns)
	%End.show()


## A message that does not end the turn.
func show_note(text: String) -> void:
	%HelpLabel.text = text
	%Help.show()


func show_defeat(turns: int) -> void:
	var lines := %End.get_node("Window/VBoxContainer")
	lines.get_node("AlertSummary").text = "The %s won in" % Bot.NAME
	%WonTurns.text = str(turns)
	%End.show()


func show_alert(text: String) -> void:
	%AlertSummary.text = text
	%Alert.show()


func show_lost_fight(result: Combat.Result) -> void:
	%ContactAlertDefenderDamage.text = str(result.dealt)
	%ContactAlertAttackerDamage.text = str(result.taken)
	%ContactAlert.show()


func show_bounty_choice(bounty: BountyData) -> void:
	var kind := "ship" if bounty.ship_combat else "ground"
	%BountyLevel.texture = _person(bounty.level)
	%BountyNameLabel.text = bounty.title
	%CombatTexture.texture = load("res://images/%s-combat.svg" % kind)
	%CombatLabel.text = "%s Combat" % kind.capitalize()
	%AttackTexture.texture = load("res://images/%s-attack.svg" % kind)
	%AttackLabel.text = "%s Attack" % kind.capitalize()
	%AttackValue.text = str(bounty.attack)
	%ContactPrompt.show()


func show_defeated_bounty(bounty: BountyData, result: Combat.Result) -> void:
	%DefeatedBountyLevel.texture = _person(bounty.level)
	%DefeatedBountyNameLabel.text = bounty.title
	%ContactDefenderDamage.text = str(result.dealt)
	%ContactAttackerDamage.text = str(result.taken)
	%BountyKillReward.text = str(bounty.kill_reward)
	%BountyKillFame.text = str(bounty.kill_fame)
	%BountyDeliverTo.text = bounty.destination
	%BountyDeliverReward.text = str(bounty.deliver_reward)
	%BountyDeliverFame.text = str(bounty.deliver_fame)
	var lost := bounty.rep_lost != ""
	var gained := bounty.rep_gained != ""
	%NegativeRepContainer.visible = lost
	%NegativeRepContainer2.visible = lost
	%PositiveRepContainer.visible = gained
	%DeliverRepContainer.visible = lost or gained
	if lost:
		for label: Label in [%NegativeRepLabel, %NegativeRepLabel2]:
			label.text = Factions.NAMES[bounty.rep_lost]
		for icon: TextureRect in [%NegativeRepTexture, %NegativeRepTexture2]:
			icon.texture = Factions.icon(bounty.rep_lost)
	if gained:
		%PositiveRepLabel.text = Factions.NAMES[bounty.rep_gained]
		%PositiveRepTexture.texture = Factions.icon(bounty.rep_gained)
	%ContactPrompt2.show()


func show_offer(offer: Contacts.Offer, can_join: bool, can_use_service: bool) -> void:
	%CrewSummary.text = offer.text
	%Join.visible = offer.join_cost >= 0
	%Join.disabled = not can_join
	%JoinLabel.text = "%dK" % offer.join_cost
	%Hire.visible = offer.service != ""
	%Hire.disabled = not can_use_service
	_offered_service = offer.service
	for service in SERVICES:
		(get_node("%Hire" + service) as CanvasItem).visible = service == offer.service
	%CrewPrompt.show()


## Asks which crew member makes room for [param newcomer].
func show_replacement(newcomer: String, slots: Array[CardSlot]) -> void:
	for child in _replace_list.get_children():
		_replace_list.remove_child(child)
		child.queue_free()
	var title := Label.new()
	title.text = "Your crew is full.\nWho leaves so %s can join?" % newcomer
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replace_list.add_child(title)
	for slot in slots:
		var member := slot.card as CrewData
		var button := Button.new()
		button.text = "%s (%s)" % [member.title, ", ".join(member.skills)]
		button.tooltip_text = "%s leaves your crew for good" % member.title
		button.pressed.connect(func() -> void:
			_replace.hide()
			replacement_chosen.emit(slot))
		_replace_list.add_child(button)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(func() -> void:
		_replace.hide()
		replacement_cancelled.emit())
	_replace_list.add_child(cancel)
	_replace.show()


func _build_replace_popup() -> void:
	_replace.name = "ReplaceCrew"
	_replace.theme_type_variation = &"Backdrop"
	_replace.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_replace.visible = false
	var window := PanelContainer.new()
	window.name = "Window"
	var style := Palette.box(Palette.HULL, Palette.SIGNAL, 8)
	style.set_content_margin_all(14)
	window.add_theme_stylebox_override(&"panel", style)
	window.set_anchors_preset(Control.PRESET_CENTER)
	window.grow_horizontal = Control.GROW_DIRECTION_BOTH
	window.grow_vertical = Control.GROW_DIRECTION_BOTH
	window.custom_minimum_size.x = 260
	_replace_list.add_theme_constant_override(&"separation", 6)
	window.add_child(_replace_list)
	_replace.add_child(window)
	add_child(_replace)


func show_smuggling(encounter: Smuggling.Encounter) -> void:
	_choices = encounter.choices
	%FailedLabel.text = encounter.text
	var buttons: Array[Button] = [%FailedSell, %FailedSell2]
	for i in buttons.size():
		buttons[i].visible = i < _choices.size()
		if buttons[i].visible:
			buttons[i].text = _choices[i].text
	%Prompt.show()


func show_job_report(report: Jobs.Report) -> void:
	%JobCompleted.visible = report.completed
	%JobFailed.visible = report.failed
	%JobInfluencePassed.visible = report.influence_passed
	%JobInfluenceFailed.visible = report.influence_failed
	%JobInfluenceFailed2.visible = report.influence_failed_early
	%JobDiscard.visible = report.discarded
	%JobDiscardButton.visible = report.discarded
	%JobDamage.visible = report.damaged
	%JobMoney.visible = report.paid
	%JobDefeated.visible = report.defeated and report.note == ""
	%JobDefeatedSkill.visible = report.note != ""
	%JobDefeatedSkill.text = report.note
	%JobNegativeRepButton.visible = report.lost_rep != ""
	if report.lost_rep != "":
		%JobRepTexture.texture = Factions.icon(report.lost_rep)
		%JobRepLabel.text = Factions.NAMES[report.lost_rep]
	%JobAlert.show()


func _on_service_pressed() -> void:
	%CrewPrompt.hide()
	service_chosen.emit(_offered_service)


func _on_smuggling_choice(index: int) -> void:
	# The action may replace the choices (after a fight), and returns true when done.
	if (_choices[index].action as Callable).call():
		%Prompt.hide()
		smuggling_resolved.emit()


func _person(level: int) -> Texture2D:
	return load("res://images/person%d.svg" % level)


func _on_press(path: String, action: Callable) -> void:
	(get_node(path) as Button).pressed.connect(action)


func _close_with(path: String, dialog: CanvasItem, result: Signal) -> void:
	_on_press(path, func() -> void:
		dialog.hide()
		result.emit())
