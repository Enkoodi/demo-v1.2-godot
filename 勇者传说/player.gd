class_name Player
extends CharacterBody2D # 继承自 2D 角色物理身体

# 枚举：定义角色面朝方向（向左为 -1，向右为 1）
enum Direction {
	LEFT = -1,
	RIGHT = +1,
}

# 枚举：定义玩家所有可能的状态
enum State {
	IDLE,           # 0: 待机
	RUNNING,        # 1: 跑步
	JUMP,           # 2: 跳跃
	FALL,           # 3: 坠落
	LANDING,        # 4: 着陆缓和
	WALL_SLIDING,   # 5: 贴墙下滑
	WALL_JUMP,      # 6: 蹬墙跳/踢墙跳
	ATTACK_1,       # 7: 普通攻击一段
	ATTACK_2,       # 8: 普通攻击二段
	ATTACK_3,       # 9: 普通攻击三段
	HURT,           # 10: 受击僵直
	DYING,          # 11: 死亡
	SLIDING_START, # 12: 滑行起手
	SLIDING_LOOP,    # 13: 滑行循环中
	SLIDING_END,    # 14: 滑行收招
}

enum AerialAttack3Phase {
	NONE,
	SLAM,
}

# --- 常量配置 ---
const GROUND_STATES := [
	State.IDLE, State.RUNNING, State.LANDING,
	State.ATTACK_1, State.ATTACK_2 , State.ATTACK_3,
] # 归类哪些状态属于“脚踩在地上”

const AIR_ATTACK_START_STATES := [
	State.JUMP, State.FALL,
]

const SLIDE_STATES := [
	State.SLIDING_START, State.SLIDING_LOOP, State.SLIDING_END,
] # 滑铲全程无敌（动画轨道有 1 帧延迟，需代码立即关闭受击箱）

const RUN_SPEED := 160.0             # 基础跑步最大速度
const FLOOR_ACCELERATION := RUN_SPEED / 0.2  # 地面加速度（计算得出：从 0 加速到满速需要 0.2 秒）
const AIR_ACCELERATION := RUN_SPEED / 0.05   # 空中加速度（0.05秒内就能瞬间满速，赋予玩家极高空中变向灵敏度）
const JUMP_VELOCITY := -400.0        # 跳跃冲力（向上为负）
const WALL_JUMP_VELOCITY := Vector2(350, -400) # 蹬墙跳产生的弹射速度（X 轴斜向上弹开，Y 轴向上）
const KNOCKBACK_AMOUNT := 350.0      # 受击时的击退速度
const SLIDING_DURATION := 0.3        # 滑行的持续时间（秒）
const SLIDING_SPEED := 256.0         # 滑行时的极快速度（比跑步快得多）
const SLIDING_ENERGY := 0.0          # 滑行需要消耗的体力值（精力）
const LANDING_HEIGHT := 120.0        # 触发高空落地缓冲动画的最小下落高度阈值
const WALL_SLIDE_INITIAL_SPEED := 48.0  # 每次抓墙时的起始下滑速度
const WALL_SLIDE_MAX_SPEED := 120.0     # 贴墙下滑期间允许的最大下落速度
const HURT_JUMP_BUFFER_TIME := 0.12     # 受击期间记录的跳跃预输入时长（受击结束后才生效）
const ATTACK_3_COMBO_CANCEL_FROM := 0.3 # attack_3 播放至此秒后可截断并接 attack_1（总长 0.7s）
const AERIAL_ATTACK_LUNGE_SPEED := 120.0
const AERIAL_ATTACK_LUNGE_DECAY := 480.0
const AERIAL_ATTACK_3_POSE_AT := 0.15 # 空中第三段：动画播放到此时间后定格；下落从起手即开始
const AERIAL_ATTACK_3_SLAM_GRAVITY_MULT := 5.0
const AERIAL_ATTACK_MAX_STEPS := 3 # 单次滞空最多 3 段攻击
const AERIAL_ATTACK_3_SLAM_MAX_SPEED := 700.0

@export var can_combo := false       # 是否允许连招（通常通过动画轨道的事件来精确开/关）
@export var direction := Direction.RIGHT:
	set(v):
		direction = v
		if not is_node_ready():
			await ready
		graphics.scale.x = direction # 通过 Setter 实现图片的自动左右翻转

# --- 幕后核心运行变量 ---
var default_gravity := ProjectSettings.get("physics/2d/default_gravity") as float # 全局默认重力大小
var is_first_tick = true         # 标记：是否为新进入某个状态的第一帧（用于处理起跳瞬间等抹除重力的逻辑）
var is_combo_requested = false   # 标记：玩家是否在当前攻击还没播完时，就已经按下了下一次攻击（预留连招缓冲）
var pending_damage: Damage       # 缓存：等待处理的受击伤害数据
var fall_from_y: float           # 记录：开始下落时的 Y 轴高度（用来计算摔得有多深）
var interactable_with: Array[Interactable] = [] # 列表：玩家当前正站在哪些可交互物品（如宝箱、门）的范围内
var hurt_jump_buffer_left := 0.0 # 受击期间按跳的预输入剩余时间
var is_aerial_attacking := false
var aerial_attack_3_phase := AerialAttack3Phase.NONE
var aerial_attack_3_pose_locked := false
var aerial_combo_step := 0 # 0=下一段为 attack_1，3=本轮空中攻击已用完
var is_in_river := false  # 玩家是否在河流中
var _river_sound_timer := 0.0  # 河流移动音效计时器
var _river_sound_interval := 0.5  # 河流音效播放间隔（秒）

# --- 子组件节点引用 ---
@onready var graphics: Node2D = $Graphics
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var coyote_timer: Timer = $CoyoteTimer         # 土狼时间计时器：离开平台边缘后的一小段时间内依然允许起跳
@onready var jump_request_timer: Timer = $JumpRequestTimer # 跳跃预输入计时器：快落地前提前按跳，落地瞬间自动起跳
@onready var hand_checker: RayCast2D = $Graphics/HandChecker # 射线检测：手部是否碰墙
@onready var foot_checker: RayCast2D = $Graphics/FootChecker # 射线检测：脚部是否碰墙/是否有低矮障碍
@onready var state_machine: StateMachine = $StateMachine
@onready var stats: Stats = Game.player_stats           # 联动全局单例，直接获取玩家的数据组件（血量、体力）
@onready var invincible_timer: Timer = $InvincibleTimer # 无敌时间计时器（受击后闪烁防连打）
@onready var slide_request_timer: Timer = $SlideRequestTimer # 滑行预输入/缓存计时器
@onready var hurtbox: Area2D = $Graphics/Hurtbox
@onready var interaction_icon: AnimatedSprite2D = $InteractionIcon # UI：头顶弹出的“E键交互”图标
@onready var game_over_screen: Control = $CanvasLayer/GameOverScreen # UI：死亡界面
@onready var pause_screen: Control = $CanvasLayer/PauseScreen       # UI：暂停界面


func _ready() -> void:
	stand(default_gravity, 0.01) # 初始化，原地站立并应用微弱的时间间隔算一次物理叠加


# 内置虚函数：处理未被 UI 拦截的玩家按键输入
func _unhandled_input(event: InputEvent) -> void:
	# 1. 按下跳跃
	if event.is_action_pressed("jump"):
		if state_machine.current_state == State.HURT:
			# 受击期间只记录短预输入，不打断受击动画
			hurt_jump_buffer_left = HURT_JUMP_BUFFER_TIME
		else:
			jump_request_timer.start() # 开启预输入时钟（默认可能就 0.1 秒，如果这期间落地了就会立刻起跳）
		
	# 2. 松开跳跃
	if event.is_action_released("jump"):
		jump_request_timer.stop()
		# 【小跳控制】如果松开跳跃键时角色仍处于急速上升阶段（velocity.y 负得很多）
		if velocity.y < JUMP_VELOCITY / 2:
			velocity.y = JUMP_VELOCITY / 2 # 强行把上升速度砍半，实现“轻轻点按跳得低，长按跳得高”的手感
			
	# 3. 攻击连招输入
	if event.is_action_pressed("attack"):
		# 地面第三段过取消点才可截断连回第一段；空中第三段必须播完
		if (
			not is_aerial_attacking
			and state_machine.current_state == State.ATTACK_3
			and _attack_3_past_cancel_point()
		):
			is_combo_requested = true
	elif event.is_action_released("attack") and can_combo and not _is_aerial_combo_locked():
		is_combo_requested = true # 松开攻击：在 can_combo 窗口内预输入下一段（空中由段数计数，不走连招缓冲）
		
	# 4. 松开滑行键
	if event.is_action_released("slide"):
		slide_request_timer.start() # 开启滑行指令缓存
		
	# 5. 按下交互键（如 E）且面前有可交互的目标
	if event.is_action_pressed("interact") and interactable_with:
		# 永远与最后加入列表（离得最近或最新遇到）的物品进行交互
		interactable_with.back().interact()
	
	# 6. 消耗能量回血
	if event.is_action_pressed("heal"):
		_try_heal_with_energy()
	
	# 7. 按下暂停键
	if event.is_action_pressed("pause"):
		pause_screen.show_pause() # 唤出暂停菜单（会触发其内部的暂停逻辑）


# 由外部状态机（StateMachine）每帧循环调用的物理处理中心
func tick_physics(state: State, delta: float) -> void:
	# 如果交互列表不为空，就把头顶的“E键图标”亮起来，否则隐藏
	interaction_icon.visible = not interactable_with.is_empty()
	
	# 无敌时间内的受击视觉反馈：利用正弦函数（sin）让角色的透明度产生极快的忽明忽暗闪烁效果
	if invincible_timer.time_left > 0:
		graphics.modulate.a = sin(Time.get_ticks_msec() / 30) * 0.5 + 0.5
	else:
		graphics.modulate.a = 1 # 正常情况恢复完全不透明
	
	# 受击输入跳跃缓冲
	if state == State.HURT and hurt_jump_buffer_left > 0:
		# 输入缓冲倒计时
		hurt_jump_buffer_left = maxf(0.0, hurt_jump_buffer_left - delta)
	
	match state: # 根据当前状态，命令物理身体做不同的位移
		State.IDLE, State.RUNNING, State.FALL:
			move(default_gravity, delta) # 正常移动，应用正常重力
			
			
		State.JUMP:
			# 物理手感优化，如果是刚决定起跳的第 1 帧，不计算重力（gravity=0），让负向起跳速度完美爆发
			# 之后的帧再恢复计算重力，让角色受重力牵引慢慢减速直至下落
			move(0.0 if is_first_tick else default_gravity, delta)
			
		State.LANDING:
			stand(default_gravity, delta) # 落地硬直时，迅速摩擦减速直至停下，同时受重力吸附在地面
			
		State.WALL_SLIDING:
			move(default_gravity / 10, delta) # 贴墙下滑：重力被剧烈削减，缓慢加速
			velocity.y = minf(velocity.y, WALL_SLIDE_MAX_SPEED) # 限制下滑上限，避免越滑越快失控
			# 强制调整脸部朝向：利用 get_wall_normal() 获取墙壁的法线（如果向右撞墙，墙反作用力向左，X 负值，脸改为向左朝外）
			direction = Direction.LEFT if get_wall_normal().x < 0 else Direction.RIGHT
		
		State.WALL_JUMP:
			if state_machine.state_time < 0.1: # 蹬墙跳开头的 0.1 秒内
				stand(0.0 if is_first_tick else default_gravity, delta) # 产生一个短暂的定格弹射，脸朝向反方向
				direction = Direction.LEFT if get_wall_normal().x < 0 else Direction.RIGHT
			else:
				move(default_gravity, delta) # 0.1 秒后恢复正常的空中物理移动控制
		
		State.ATTACK_1, State.ATTACK_2, State.ATTACK_3:
			if is_aerial_attacking:
				_aerial_attack_physics(state, delta)
			else:
				stand(default_gravity, delta)
		
		State.HURT, State.DYING:
			stand(default_gravity, delta) # 挨打和死亡时玩家失去控制权
		
		State.SLIDING_START, State.SLIDING_LOOP:
			slide(delta) # 滑行阶段
		
		State.SLIDING_END:
			stand(default_gravity, delta) # 滑行结束
			
	is_first_tick = false # 只要跑完一帧，第一帧标记立刻失效




# 通用移动处理函数（包含了输入读取和阻尼加速）
func move(gravity: float, delta: float) -> void:
	# 获取玩家左/右键盘或摇杆的输入轴（左=-1，无=0，右=1）
	var movement := Input.get_axis("move_left", "move_right")
	# 核心手感调优：如果在地上，用正常的地面摩擦加速度；如果在空中，用极高的空气加速度实现瞬间转向
	var ACCELERATION = FLOOR_ACCELERATION if is_on_floor() else AIR_ACCELERATION
	
	# 平滑插值计算 X 轴速度（河流中速度打八折）
	velocity.x = move_toward(velocity.x, movement * RUN_SPEED * get_river_speed_multiplier(), ACCELERATION * delta)
	# 垂直方向应用重力
	velocity.y += gravity * delta
	
	# 如果玩家正推着摇杆，根据推的方向实时改变角色图片朝向
	if not is_zero_approx(movement):
		direction = Direction.LEFT if movement < 0 else Direction.RIGHT
	
	# 在河流中移动时播放音效
	if is_in_river and is_on_floor() and not is_zero_approx(velocity.x):
		_river_sound_timer += delta
		if _river_sound_timer >= _river_sound_interval:
			_river_sound_timer = 0.0
			SoundManager.play_sfx("move_river", 9)  # 河流中移动音效
		
	move_and_slide() # 交付 Godot 进行最终的 2D 物理碰撞和滑行计算

func _set_hurtbox_vulnerable(vulnerable: bool) -> void:
	hurtbox.monitorable = vulnerable


func _attack_3_past_cancel_point() -> bool:
	if state_machine.current_state != State.ATTACK_3:
		return false
	# 状态机时间与动画时间双保险（避免 current_animation 未同步导致判定失败）
	if state_machine.state_time >= ATTACK_3_COMBO_CANCEL_FROM:
		return true
	if animation_player.is_playing() and animation_player.current_animation == &"attack_3":
		return animation_player.current_animation_position >= ATTACK_3_COMBO_CANCEL_FROM
	return false


# 判断是否满足攀墙下滑条件（必须贴着墙，且手、脚部的两条短射线同时碰墙，防止头顶碰到天花板误触发）
func can_wall_slide() -> bool:
	return is_on_wall() and hand_checker.is_colliding() and foot_checker.is_colliding()

# 判断是否应该执行滑行（滑行指令未过期、精力够、且脚下踩着东西没有悬空）
func should_slide() -> bool:
	if is_in_river:
		return false
	if slide_request_timer.is_stopped():
		return false
	if stats.energy < SLIDING_ENERGY:
		return false
	return not foot_checker.is_colliding()


# 进入河流区域
func enter_river() -> void:
	is_in_river = true


# 离开河流区域
func exit_river() -> void:
	is_in_river = false


# 获取河流中的速度倍率
func get_river_speed_multiplier() -> float:
	return 0.6 if is_in_river else 1.0


# 原地刹车函数：平滑地将当前 X 速度降到 0
func stand(gravity: float, delta : float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, FLOOR_ACCELERATION * delta)
	velocity.y += gravity * delta
	move_and_slide()


func _is_aerial_combo_locked() -> bool:
	# 滞空且已用过至少一段：由按键段数推进，不用动画 can_combo 缓冲
	return not is_on_floor() and aerial_combo_step > 0


func _peek_aerial_attack_state() -> int:
	if aerial_combo_step >= AERIAL_ATTACK_MAX_STEPS:
		return -1
	match aerial_combo_step:
		0: return State.ATTACK_1
		1: return State.ATTACK_2
		2: return State.ATTACK_3
	return -1


func _is_aerial_attack_entry(from: State, to: State) -> bool:
	if to == State.ATTACK_1:
		return from in AIR_ATTACK_START_STATES
	if to == State.ATTACK_2:
		return from == State.FALL and aerial_combo_step == 1
	if to == State.ATTACK_3:
		return from == State.FALL and aerial_combo_step == 2
	return false


func _on_aerial_attack_segment_started(to: State) -> void:
	is_aerial_attacking = true
	aerial_combo_step += 1
	if to == State.ATTACK_3:
		aerial_attack_3_phase = AerialAttack3Phase.SLAM
		aerial_attack_3_pose_locked = false
	else:
		aerial_attack_3_phase = AerialAttack3Phase.NONE
		aerial_attack_3_pose_locked = false


func _clear_aerial_attack_mode() -> void:
	if not animation_player.is_playing() and animation_player.current_animation != &"":
		animation_player.play()
	is_aerial_attacking = false
	aerial_attack_3_phase = AerialAttack3Phase.NONE
	aerial_attack_3_pose_locked = false


func _reset_aerial_combo() -> void:
	aerial_combo_step = 0
	_clear_aerial_attack_mode()


func _clear_aerial_attack() -> void:
	_clear_aerial_attack_mode()


func _aerial_attack_physics(state: State, delta: float) -> void:
	match state:
		State.ATTACK_1, State.ATTACK_2:
			velocity.y = 0.0
			if is_first_tick:
				velocity.x = direction * AERIAL_ATTACK_LUNGE_SPEED
			else:
				velocity.x = move_toward(velocity.x, 0.0, AERIAL_ATTACK_LUNGE_DECAY * delta)
			move_and_slide()
		
		State.ATTACK_3:
			if is_aerial_attacking:
				if aerial_attack_3_phase != AerialAttack3Phase.SLAM:
					aerial_attack_3_phase = AerialAttack3Phase.SLAM
				if not aerial_attack_3_pose_locked:
					if (
						animation_player.current_animation == &"attack_3"
						and animation_player.is_playing()
						and animation_player.current_animation_position >= AERIAL_ATTACK_3_POSE_AT
					):
						aerial_attack_3_pose_locked = true
						animation_player.pause()
						animation_player.seek(AERIAL_ATTACK_3_POSE_AT, true)
			velocity.y += default_gravity * AERIAL_ATTACK_3_SLAM_GRAVITY_MULT * delta
			velocity.y = minf(velocity.y, AERIAL_ATTACK_3_SLAM_MAX_SPEED)
			velocity.x = move_toward(velocity.x, 0.0, AERIAL_ATTACK_LUNGE_DECAY * delta)
			move_and_slide()


# 滑行物理函数
func slide(delta: float) -> void:
	# 速度直接焊死为：当前的脸朝向(1 或 -1) * 极高的滑行常数速度，无视玩家方向键输入
	velocity.x = graphics.scale.x * SLIDING_SPEED
	velocity.y += default_gravity * delta # 滑行时依然会掉下悬崖
	move_and_slide()


# 触发死亡
func die() -> void:
	game_over_screen.show_game_over() 


# 被 Interactable 交互物调用的注册函数
func register_interactable(v: Interactable) -> void:
	if state_machine.current_state == State.DYING:
		return # 死人不能注册交互
	if v in interactable_with:
		return # 防止重复添加
	interactable_with.append(v) # 塞入待交互列表
	
func unregister_interactable(v: Interactable) -> void:
	interactable_with.erase(v) # 从待交互列表中划掉


## 状态机的条件逻辑网（决定下一帧去哪个状态）
func get_next_state(state: State) -> int:
	# 血量为 0 时，如果已经是 DYING 保持现状，否则强行切到 DYING
	if stats.health == 0:
		return StateMachine.KEEP_CURRENT if state == State.DYING else State.DYING
	
	# 受击（滑铲期间忽略，避免起手帧仍带跑步受击箱被打中）
	if pending_damage:
		if state in SLIDE_STATES:
			pending_damage = null
		else:
			return State.HURT
	
	# 跳跃条件深度优化：
	# can_jump: 踩在地上，或者（刚走下悬崖）土狼时间还没倒计时结束
	var can_jump := is_on_floor() or coyote_timer.time_left > 0
	# should_jump: 满足跳跃能力，且（刚要落地前或者按下跳跃时）预输入时间还没走完
	var should_jump := can_jump and jump_request_timer.time_left > 0
	
	# 受击/死亡动画播放期间不允许起跳（避免打断受击硬直）
	if should_jump and state != State.HURT and state != State.DYING:
		return State.JUMP # 成功起跳
		
	# 地面坠落：如果当前名义上是地面状态，物理上却脚悬空了（比如走着走着一脚踩空落入悬崖） -> 转换为坠落状态
	if state in GROUND_STATES and not is_on_floor() and not is_aerial_attacking:
		return State.FALL
		
	var movement := Input.get_axis("move_left", "move_right")
	# 判断是否绝对静止：按键没按，且物理 X 轴速度基本为 0
	var is_still := is_zero_approx(movement) and is_zero_approx(velocity.x)
	
	match state:
		State.IDLE:
			if Input.is_action_just_pressed("attack"): return State.ATTACK_1
			if should_slide(): return State.SLIDING_START
			if not is_still: return State.RUNNING # 动了就变跑步
				
		State.RUNNING:
			if Input.is_action_just_pressed("attack"): return State.ATTACK_1
			if should_slide(): return State.SLIDING_START
			if is_still: return State.IDLE        # 停了就变发呆
				
		State.JUMP:
			if Input.is_action_just_pressed("attack"):
				var aerial_atk := _peek_aerial_attack_state()
				if aerial_atk >= 0:
					return aerial_atk
			if velocity.y >= 0: return State.FALL # 当跳到最高点，垂直速度由负变正的一瞬间，转换为下落状态
				
		State.FALL:
			if Input.is_action_just_pressed("attack"):
				var aerial_atk := _peek_aerial_attack_state()
				if aerial_atk >= 0:
					return aerial_atk
			if is_on_floor(): # 掉到地上了
				var height := global_position.y - fall_from_y # 计算总共摔了多深
				# 如果掉下来的落差高度超过了 100 像素，强行进入 LANDING 着陆吃力硬直动画；否则丝滑直接切入 RUNNING 继续跑
				return State.LANDING if height >= LANDING_HEIGHT else State.RUNNING
			if can_wall_slide():
				return State.WALL_SLIDING # 下落时如果摸到墙，变滑墙
		
		State.LANDING:
			if not animation_player.is_playing(): return State.IDLE # 等硬直动画播完才能恢复自由身
		
		State.WALL_SLIDING:
			if jump_request_timer.time_left > 0: return State.WALL_JUMP # 蹬墙跳
			if is_on_floor(): return State.IDLE
			if not is_on_wall(): return State.FALL                      # 滑着滑着墙没了，变下落
		
		State.WALL_JUMP:
			if can_wall_slide() and not is_first_tick: return State.WALL_SLIDING # 蹬墙跳后再次摸到墙，继续滑墙
			if velocity.y >= 0: return State.FALL
		
		# 经典的三段连招派生状态机控制：
		State.ATTACK_1:
			if is_aerial_attacking:
				if not animation_player.is_playing():
					return State.FALL
			elif not animation_player.is_playing():
				return State.ATTACK_2 if is_combo_requested else State.IDLE
		
		State.ATTACK_2:
			if is_aerial_attacking:
				if not animation_player.is_playing():
					return State.FALL
			elif not animation_player.is_playing():
				return State.ATTACK_3 if is_combo_requested else State.IDLE
		
		State.ATTACK_3:
			if is_aerial_attacking:
				if aerial_attack_3_phase == AerialAttack3Phase.SLAM and is_on_floor():
					return State.IDLE
				return StateMachine.KEEP_CURRENT
			if _attack_3_past_cancel_point():
				if Input.is_action_pressed("attack"):
					is_combo_requested = true
				if is_combo_requested:
					return State.ATTACK_1
			if not animation_player.is_playing():
				return State.IDLE
		
		State.HURT:
			if not animation_player.is_playing():
				# 受击期间记录的短预输入：动画结束后、仍在地面时立刻起跳
				if can_jump and hurt_jump_buffer_left > 0:
					hurt_jump_buffer_left = 0
					return State.JUMP
				return State.IDLE # 受击动画播完，恢复控制
		
		State.SLIDING_START:
			if not animation_player.is_playing(): return State.SLIDING_LOOP # 滑行起手动作完了进入循环滑行
		
		State.SLIDING_END:
			if not animation_player.is_playing(): return State.IDLE
		
		State.SLIDING_LOOP:
			# 如果滑行时间到了（0.3秒）或者中途一头撞墙上了 -> 进入滑行收招阶段
			if state_machine.state_time > SLIDING_DURATION or is_on_wall():
				return State.SLIDING_END
		
	return StateMachine.KEEP_CURRENT # 没发生任何改变，维持原样


# 状态切换的执行节点（只在切换的瞬间执行一次）
func transition_state(from: State, to: State) -> void:
	# 状态过渡处理：如果从空中回到了地面，彻底掐断土狼时间时钟
	if from not in GROUND_STATES and to in GROUND_STATES:
		coyote_timer.stop()
	
	# 滑铲：立即关闭受击箱（不等待动画轨道下一帧才生效）
	if to in SLIDE_STATES:
		_set_hurtbox_vulnerable(false)
	elif from in SLIDE_STATES:
		_set_hurtbox_vulnerable(true)
	
	match to:
		State.IDLE:
			if is_on_floor() or from == State.LANDING:
				_reset_aerial_combo()
			elif is_aerial_attacking:
				_clear_aerial_attack_mode()
			animation_player.play("idle")
		
		State.RUNNING:
			_reset_aerial_combo()
			animation_player.play("running")
			
		State.JUMP:
			animation_player.play("jump")
			velocity.y = JUMP_VELOCITY # 注入暴力的向上初速度
			coyote_timer.stop()        # 物理上已经起跳，作废土狼时间
			jump_request_timer.stop()  # 消耗掉跳跃请求
			SoundManager.play_sfx("Jump", 0)
			
		State.FALL:
			if from in [State.ATTACK_1, State.ATTACK_2, State.ATTACK_3] and is_aerial_attacking:
				_clear_aerial_attack_mode()
			animation_player.play("fall")
			# 如果原本踩在地上，突然变悬空了（说明是从平台边缘走空掉下去的，而不是自己跳起来的）
			if from in GROUND_STATES:
				coyote_timer.start() # 留给玩家零点几秒的反应时间，在这期间按跳也能跳！
			fall_from_y = global_position.y # 记录掉落起点高度
			
		State.LANDING:
			_reset_aerial_combo()
			animation_player.play("landing")
			SoundManager.play_sfx("Landing", 0)
		
		State.WALL_SLIDING:
			_reset_aerial_combo()
			animation_player.play("wall_sliding")
			# 重新抓墙时重置过快下落速度（蹭墙跳循环不会继承蹬墙跳/坠落速度）
			if velocity.y > 0 and velocity.y >  WALL_SLIDE_INITIAL_SPEED:
				velocity.y = WALL_SLIDE_INITIAL_SPEED
			if velocity.y < 0:
				velocity.y = 0
				
		State.WALL_JUMP:
			animation_player.play("jump")
			velocity = WALL_JUMP_VELOCITY # 赋予蹬墙跳初速度
			velocity.x *= get_wall_normal().x # 借助墙壁反作用力法线，自动弹向墙壁相反的外侧！
			jump_request_timer.stop()
			SoundManager.play_sfx("Jump2", 0)
			
		State.ATTACK_1:
			if _is_aerial_attack_entry(from, to):
				_on_aerial_attack_segment_started(State.ATTACK_1)
			elif from not in [State.ATTACK_2, State.ATTACK_3]:
				_clear_aerial_attack_mode()
			# 从地面第三段截断接入时强制从头播放，避免动画卡在后段
			if from == State.ATTACK_3 and not is_aerial_attacking:
				animation_player.stop()
			animation_player.play("attack_1")
			is_combo_requested = false
			SoundManager.play_sfx("Attack", 0)
			
		State.ATTACK_2:
			if _is_aerial_attack_entry(from, to):
				_on_aerial_attack_segment_started(State.ATTACK_2)
			elif from not in [State.ATTACK_1, State.ATTACK_3]:
				_clear_aerial_attack_mode()
			animation_player.play("attack_2")
			is_combo_requested = false
			SoundManager.play_sfx("Attack2", 0.02)
			
		State.ATTACK_3:
			if _is_aerial_attack_entry(from, to):
				_on_aerial_attack_segment_started(State.ATTACK_3)
			elif from not in [State.ATTACK_2] and not is_aerial_attacking:
				_clear_aerial_attack_mode()
			animation_player.play("attack_3")
			is_combo_requested = false
			SoundManager.play_sfx("Attack3", 0)
			
		State.HURT:
			if is_aerial_attacking:
				_clear_aerial_attack_mode()
			animation_player.play("hurt")
			jump_request_timer.stop() # 受击瞬间清空常规跳跃预输入，防止打断受击
			Game.shake_camera(4) # 挨打震屏！震幅为 4
			stats.health -= pending_damage.amount # 扣血
			# 计算受击后被击退的方向
			var dir := pending_damage.source.global_position.direction_to(global_position)
			velocity = dir * KNOCKBACK_AMOUNT # 施加击退力
			pending_damage = null # 斩断伤害链
			invincible_timer.start() # 开启闪烁无敌保护时钟
			SoundManager.play_sfx("PlayerHurt", 0)
			
		State.DYING:
			_reset_aerial_combo()
			animation_player.play("die")
			invincible_timer.stop()
			interactable_with.clear() # 清除交互对象缓存
			
			
		State.SLIDING_START:
			animation_player.play("sliding_start")
			slide_request_timer.stop() # 消耗请求
			stats.energy -= SLIDING_ENERGY # 扣除滑行体力值
			SoundManager.play_sfx("Slide", 0)
			
		State.SLIDING_LOOP: 
			animation_player.play("sliding_loop")
		
		State.SLIDING_END: 
			animation_player.play("sliding_end")
		
	is_first_tick = true # 由于更换了状态，新状态第一帧标记为true


# 当玩家的 Hurtbox 挨打时触发的信号回调
func _on_hurtbox_hurt(hitbox: Variant) -> void:
	if state_machine.current_state in SLIDE_STATES:
		return
	if invincible_timer.time_left > 0:
		return # 如果处于受击无敌闪烁期，直接免疫一切新伤害
	
	pending_damage = Damage.new()
	pending_damage.amount = 1
	pending_damage.source = hitbox.owner # 锁定伤害来源（比如怪物）
	
	# 硬核打击感：打击顿卡/时空减速技术 (Hit Stop)
	Engine.time_scale = 0.01 # 瞬间将整个游戏的时间流速砍到接近静止（0.01倍速）
	# 创建一个纯粹不受游戏物理暂停影响的真实系统延迟时钟，等待 0.15 秒 
	await get_tree().create_timer(0.15, true, false, true).timeout
	Engine.time_scale = 1 # 恢复正常时间流速。


func _try_heal_with_energy() -> void:
	if state_machine.current_state == State.DYING:
		return
	if not stats.try_heal_with_energy():
		return
	SoundManager.play_sfx("Attack2", 0.02)


# 当玩家自己的 Hitbox 打中怪物时触发的回调
func _on_hitbox_hit(hurtbox: Hurtbox) -> void:
	if hurtbox.owner is Enemy:
		stats.add_energy_from_hit()
	
	Game.shake_camera(4) # 打中怪了，相机微微一震
	
	# 同样利用时空减速（0.05秒较短的顿卡），产生极佳的主动击中打击感反馈
	Engine.time_scale = 0.01
	await get_tree().create_timer(0.05, true, false, true).timeout
	Engine.time_scale = 1
