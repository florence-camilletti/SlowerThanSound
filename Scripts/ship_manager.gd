extends Node2D
class_name ShipManager

# === NODE VARS ===
#@onready var global_view := $VC/V
@onready var entity_manager := $SVC/SV/EntityManager
@onready var map_manager := $SVC/SV/MapManager

@onready var menu_child   := $SVC/SV/HUDCamera/ShipMenu

@onready var engine_child := $SVC/SV/HUDCamera/ShipEngine
@onready var LIDAR_child  := $SVC/SV/HUDCamera/ShipLIDAR
@onready var weap_child   := $SVC/SV/HUDCamera/ShipWeapons
@onready var CPU_child    := $SVC/SV/HUDCamera/ShipCPU
var command_focus := true#If a text box is being focused

@onready var camera_node := $SVC/SV/HUDCamera

# === MENU VARS ===
var menu_choice := 0
var system_names := ["System0", "System1", "System2", "System3", "System4"]
@onready var all_system_nodes := [self.menu_child, self.engine_child, self.LIDAR_child,
                                    self.weap_child, self.CPU_child]

@onready var load_screen := $SVC/SV/HUDCamera/LoadScreen
var loading_flag := false
var load_curr_val := 0.0
var load_max_val := 100.0
var load_change_amnt := 0.01

# === MOVEMENT VARS ===
#Location details in long,lag
var sub_position = Global.map_middle

var heading := 0.0#Degrees; 0 - 360
var desire_heading := 0.0
var turning_flag := false
var turn_direction := -1#1: CW, -1: CCW
var turn_speed := 0.0
var max_turn_speed := 1.0
var turn_speed_gain := 0.05

var depth := 0.0#Meters; 0 - 240
var desire_depth := 0.0
var diving_flag := false
var dive_direction := -1#1: Sink, -1: Raise
var dive_speed := 0.0
var max_dive_speed := 0.4
var dive_speed_gain := 0.01

var speed := 0.0#Desectics; 0 - 1/12
var max_accel := 0.1
var engine_power := 0.0# 0 - 100
var velocity := Vector2(0,0)#Speed and direction

var lidar_visibility := 50.0

# === SIDEBAR VARS ===
@onready var sidebar_engine := $SVC/SV/HUDCamera/Sidebar/EngineStats
@onready var elec_reserve_text := $SVC/SV/HUDCamera/Sidebar/Elec
@onready var lube_reserve_text := $SVC/SV/HUDCamera/Sidebar/Lube
@onready var cool_reserve_text := $SVC/SV/HUDCamera/Sidebar/Cool
@onready var signal_text  := $SVC/SV/HUDCamera/Sidebar/Signal

@onready var LLF_T1_text := [$SVC/SV/HUDCamera/Sidebar/Tube1/Lock, $SVC/SV/HUDCamera/Sidebar/Tube1/Load, $SVC/SV/HUDCamera/Sidebar/Tube1/Flood]
@onready var LLF_T2_text := [$SVC/SV/HUDCamera/Sidebar/Tube2/Lock, $SVC/SV/HUDCamera/Sidebar/Tube2/Load, $SVC/SV/HUDCamera/Sidebar/Tube2/Flood]
@onready var LLF_T3_text := [$SVC/SV/HUDCamera/Sidebar/Tube3/Lock, $SVC/SV/HUDCamera/Sidebar/Tube3/Load, $SVC/SV/HUDCamera/Sidebar/Tube3/Flood]
@onready var LLF_T4_text := [$SVC/SV/HUDCamera/Sidebar/Tube4/Lock, $SVC/SV/HUDCamera/Sidebar/Tube4/Load, $SVC/SV/HUDCamera/Sidebar/Tube4/Flood]
@onready var LLF_array := [LLF_T1_text, LLF_T2_text, LLF_T3_text, LLF_T4_text]

# === SOUND VARS ===
@onready var swap_noise := $SVC/SV/ScreenSwap

func _ready() -> void:
    #Connecting signals
    self.LIDAR_child.signal_text_update.connect(on_signal_text_update)
    
    self.weap_child.tube_locked.connect(on_tube_lock)
    self.weap_child.tube_loaded.connect(on_tube_load)
    self.weap_child.tube_flooded.connect(on_tube_flood)
    self.weap_child.torpedo_launched.connect(on_torpedo_launch)
    
    for node in self.all_system_nodes:
        node.request_command_focus.connect(request_command_focus)
        node.return_command_focus.connect(return_command_focus)
            
    #Connecting systems to each other
    for node in self.all_system_nodes:
        node.set_siblings(self.all_system_nodes)
        
    #Connecting admin nodes to each other
    self.map_manager.load_map_polygons()
    self.entity_manager.set_map_manager(self.map_manager)
    self.entity_manager.set_LIDAR_manager(self.LIDAR_child)

    self.load_screen.self_modulate.a=0
    set_map_visible(false)#Menu is the starting screen

#Map and entities live outside the system nodes, so they must be hidden separately
func set_map_visible(v: bool) -> void:
    self.map_manager.set_visible(v)
    self.entity_manager.set_visible(v)

func request_command_focus() -> void:
    update_command_focus(false)
func return_command_focus() -> void:
    update_command_focus(true)
func update_command_focus(t: bool) -> void:
    self.command_focus = t
    for node in self.all_system_nodes:
        node.set_command_focus(t)

func _process(delta: float):
    #Load screen if needed
    if(self.loading_flag):
        self.load_curr_val -= (self.load_change_amnt * self.CPU_child.get_total_status())
        if(self.load_curr_val<=0):
            self.loading_flag = false
            self.load_curr_val = 0
        self.load_screen.self_modulate.a = 1.0-(self.load_max_val-self.load_curr_val)
            
    #Update ship rotation
    if(self.turning_flag):
        self.turn_speed += self.turn_speed_gain*self.turn_direction*delta * self.engine_child.get_total_status()
        self.turn_speed = clamp(self.turn_speed, -self.max_turn_speed, self.max_turn_speed)#Update turning velocity
        self.heading+=turn_speed
        while(self.heading>360):#Make sure heading stays within 0-360
            self.heading-=360
        while(self.heading<0):
            self.heading+=360
        
        if(abs(self.heading-self.desire_heading)<=1):#If close enough, stop turning
            self.heading = self.desire_heading
            self.turn_speed = 0
            self.turning_flag = false
        
        self.LIDAR_child.update_sub_rotation(self.heading)
    
    #Update ship depth
    if(self.diving_flag):
        self.dive_speed += self.dive_speed_gain*self.dive_direction*delta * self.engine_child.get_total_status()
        self.dive_speed = clamp(self.dive_speed, -self.max_dive_speed, self.dive_speed)#Update diving speed
        self.depth+=self.dive_speed
        
        if(abs(self.depth-self.desire_depth)<=2):
            self.depth = self.desire_depth
            self.dive_speed = 0
            self.diving_flag = false
    
    #Update ship speed
    #Speed it up by engine*ELC, slow it down by speed*friction
    self.speed = self.speed + (((self.engine_power*self.engine_child.get_total_status()) - (self.speed*Global.friction_coef)) * delta)
    update_vel()
    
    #Update ship position after check
    var new_sub_pos = self.sub_position+self.velocity
    if(not self.map_manager.check_collision(new_sub_pos)):
        #self.sub_position+=self.velocity
        self.sub_position = new_sub_pos
    
    #Update ship visibility
    self.lidar_visibility = calculate_lidar_visibility()
    
    #Update camera
    self.camera_node.set_position(self.sub_position+Global.camera_map_offset)
    
    #Update sidebar
    update_sidebar()
    
func _input(event):
    if(event.is_action_pressed("Enter")):
        update_command_focus(true)
    for action_indx in range(len(self.system_names)):
        if(event.is_action_pressed(system_names[action_indx])):#Check if a system event
            for sys in self.all_system_nodes:#Clear all systems
                sys.set_focus(false)
            swap_noise.play()
            self.all_system_nodes[action_indx].set_focus(true)
            set_map_visible(action_indx == Global.LIDAR)
            self.loading_flag = true
            self.load_curr_val = self.load_max_val
            #self.command_focus = (self.active_chunk != system_indx) or self.command_focus
            #update_command_focus(self.command_focus)
            #self.active_chunk = system_indx
    
func _unhandled_input(event):#Quit on ESC
    if event is InputEventKey:
        if event.pressed and event.keycode == KEY_ESCAPE:
            get_tree().quit()
    
func start_turn() -> void:
    #Determine CW or CCW
    self.turning_flag = true
    var tmp = self.desire_heading-self.heading
    while(tmp<0):
        tmp+=360
    if(tmp<=180):
        #Clockwise
        self.turn_direction = 1
    else:
        #Counter-clockwise
        self.turn_direction = -1
    
func start_dive() -> void:
    #Determine dive or raise
    self.diving_flag = true
    if(self.desire_depth<self.depth):
        #Raise
        self.dive_direction = -1
    else:
        #Sink
        self.dive_direction = 1
        
func set_heading(h: float) -> void:
    self.heading = h
    self.update_vel()
func set_desire_heading(h: float) -> void:
    self.desire_heading = h
    start_turn()
func set_depth(d: float) -> void:
    self.depth = d
func set_desire_depth(d: float) -> void:
    self.desire_depth = d
    start_dive()
func set_speed(s: float) -> void:
    self.speed = s
    self.update_vel()
func set_engine_power(a: float) -> void:
    self.engine_power = self.max_accel*a/100
func update_vel() -> void:
    self.velocity = Global.calc_desectic_vel(self.heading, self.speed)    

#TODO
#100 -> Full visible
#000 -> Full invisible
func calculate_lidar_visibility() -> float:
    var temp_depth = self.depth
    if(temp_depth <= 5):
        return 100.0
    elif(temp_depth <= 20):
        return 60.0
    elif (temp_depth <= 60):
        return 40.0 
    elif (temp_depth <= 100):
        return 20.0
    return 0.0
    
    
func emergency_speed() -> void:
    if(self.engine_power==0):
        self.engine_power=self.max_accel
    else:
        self.engine_power=0
func emergency_heading() -> void:
    self.set_desire_heading(int(self.heading+90)%360)
func emergency_depth() -> void:
    if(self.depth==0):
        self.set_desire_depth(50)
    else:
        self.set_desire_depth(0)
        
#Returns an arr about the sub's position and movement info    
func get_engine_info() -> Array:
    #[Speed, Power%, Heading, Depth]
    var rtn = [self.speed*Global.desectic_knot_ratio,
               self.engine_power/self.max_accel,
               self.heading,
               self.depth]
    return(rtn)
    
#func get_viewport_object() -> Viewport:
#    return(self.global_view)
    
func update_sidebar() -> void:
    #Update engine stats
    #POS, SPEED, ENGINE %, HEADING, DEPTH
    var output = ""
    var tmp_pos = self.sub_position*Global.desec_deg_ratio
    output += "%.4f, %.4f \n" % [tmp_pos[0], tmp_pos[1]]
    var tmp = self.get_engine_info()
    for i in tmp:
        output += "%.2f \n" % [i]
    output += "%.2f \n" % self.lidar_visibility
    self.sidebar_engine.set_text(output)
    #Update system stats

#Signaled by LIDAR when lidar timing is changed
func on_signal_text_update(s: bool) -> void:
    self.signal_text.set_visible(s)

#When new entity is selected
#Signaled by Target
func on_entity_check(curr_ent: String) -> void:
    pass
    #TODO
        
func on_tube_lock(tube_num: int) -> void:
    self.LLF_array[tube_num][0].set_visible(true)
    
func on_tube_load(tube_num: int) -> void:
    self.LLF_array[tube_num][1].set_visible(true)
    
func on_tube_flood(tube_num: int) -> void:
    self.LLF_array[tube_num][2].set_visible(true)

#When weapons launches a torp obj
#Signaled by Weapons
func on_torpedo_launch(tube_num: int, torp_obj: BasicTorp) -> void:
    self.entity_manager.add_torpedo(torp_obj)
    for n in range(3):
        self.LLF_array[tube_num][n].set_visible(false)

#Signaled by Power
func on_elec_amount_update(amnt: float) -> void:
    self.elec_reserve_text.set_text("%.2f" % amnt)
#Signaled by Oxy
func on_lube_amount_update(amnt: float) -> void:
    self.lube_reserve_text.set_text("%.2f" % amnt)
func on_coolant_amount_update(amnt: float) -> void:
    self.cool_reserve_text.set_text("%.2f" % amnt)
    
func _to_string() -> String:
    var rtn = str(self.sub_position*Global.desec_deg_ratio) + "\n"
    rtn += ("%.2f \n%.2f\n" % [self.speed*Global.desectic_knot_ratio, self.engine_power/self.max_accel])
    rtn += ("%.2f \n%.2f" % [self.heading, self.depth])
    return(rtn)

func _on_signal_timer_timeout() -> void:
   self.signal_text.set_visible(false)
