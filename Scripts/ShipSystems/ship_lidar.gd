extends ShipSystemBase

# === Map Vars ===
@onready var player_sprite := $PlayerSprite

# === Input Vars ===
@onready var sweepInputBox := $TopMask/Sweep/SweepInput
@onready var sweepLightG := $TopMask/Sweep/SweepLight/SweepLightG
@onready var sweepBox := $TopMask/Sweep/SweepBox
@onready var sweeptimer := $SweepTimer
var sweepFlag := false
var sweepRate: float
signal signal_text_update

@onready var enemyInputBox := $TopMask/Enemy/EnemyInput 
@onready var enemyLightG := $TopMask/Enemy/EnemyLight/EnemyLightG
@onready var enemyBox := $TopMask/Enemy/EnemyBox
var enemySelectFlag := false

# === Entity Vars ===
signal entity_request

# === NOISE VARS ===
@onready var ping_noise := $LIDAR_Ping

func _init() -> void:
    super._init(false, Global.LIDAR)

func _ready() -> void:
    super._ready()

func _process(delta: float) -> void:
    super._process(delta)
    if(in_focus):
        pass
        
func _input(event: InputEvent) -> void:
    #Process player input
    if(in_focus):
        if(self.command_focus_open):
            if(event.is_action_pressed("Action_U")):
                #Set sweep rate
                self.sweepInputBox.grab_focus()
                self.global_viewport.set_input_as_handled()
                self.request_command_focus.emit()
                self.sweepInputBox.clear()
            if(event.is_action_pressed("Action_I")):
                #Set enemy select
                self.enemyInputBox.grab_focus()
                self.global_viewport.set_input_as_handled()
                self.request_command_focus.emit()
                self.enemyInputBox.clear()

#Update the rotation of the player sprite    
func update_sub_rotation(deg) -> void:
    self.player_sprite.set_rotation_degrees(deg)
    
#Determines if an entity should be detected
func check_entity_detection(ent: EntityBase) -> bool:
    #TODO: FIll this out
    return(true)
    '''var curr_ent = curr_local_ent.ent_obj
    var final_detection: float
    if(is_active):
        final_detection = curr_ent.get_active_detection_level()
    else:
        final_detection = curr_ent.get_passive_detection_level()
    final_detection *= self.get_total_status()
    final_detection /= (manager_node.sub_position.distance_to(curr_ent.desec_pos))'''

func _on_timer_timeout() -> void:
    #Automatically refresh LIDAR
    entity_request.emit()
    ping_noise.play()

#Check the sweep timer box
func _on_sweep_input_text_changed(_new_text: String) -> void:
    #Check for only nums
    if(not self.sweepInputBox.text.is_empty() and not self.sweepInputBox.text.is_valid_float()):
        self.sweepInputBox.clear()

#When sweep timer box is submitted
func _on_sweep_input_text_submitted(new_text: String) -> void:
    if(len(new_text)>0):
        self.sweepRate = float(new_text)
        self.sweepFlag = (sweepRate!=0)
        self.sweepLightG.set_visible(self.sweepFlag)
        if(self.sweepFlag):
            #Start timer
            self.sweeptimer.start(self.sweepRate)
            self.sweepBox.set_text(str(self.sweepRate))
            self.signal_text_update.emit(true)
        else:
            #Stop timer
            self.sweeptimer.stop()
            self.sweepBox.set_text("====")
            self.signal_text_update.emit(false)
                
    self.sweepInputBox.clear()
    self.sweepInputBox.release_focus()


func _on_enemy_input_text_submitted(new_text: String) -> void:
    if(len(new_text)>0):
        print(new_text)
        try_new_selection
    self.enemyInputBox.clear()
    self.enemyInputBox.release_focus()
