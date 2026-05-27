extends Enemy # 继承自 Enemy 基础类，说明它拥有父类定义的移动、速度等属性

# 定义一个名为 State 的枚举，用来代表敌人的所有可能状态
enum State {
	IDLE,  # 0: 待机/空闲
	WALK,  # 1: 游荡/行走
	RUN,   # 2: 奔跑（通常是发现玩家后追逐）
	HURT,  # 3: 受伤
	DYING, # 4: 死亡中
}

const KNOCKBACK_AMOUNT := 150.0 # 常量：受到攻击时的击退力度（速度值）

var pending_damage: Damage # 变量：用来临时存储“等待处理”的伤害数据对象

# @onready 表示在节点完全加载到场景树后，再获取对应的子节点引用
@onready var wall_checker: RayCast2D = $Graphics/WallChecker     # 墙壁检测射线（防止撞墙）
@onready var player_checker: RayCast2D = $Graphics/PlayerChecker # 玩家检测射线（视线）
@onready var floor_checker: RayCast2D = $Graphics/FloorChecker   # 地面检测射线（防止掉落悬崖）
@onready var calm_down_timer: Timer = $CalmDownTimer             # 冷静计时器（玩家消失后多久恢复冷静）

# 函数：判断是否能看到玩家
func can_see_player() -> bool:
	if not player_checker.is_colliding(): # 如果视线射线没有碰撞到任何东西
		return false # 返回看不到
	# 如果碰撞到了，判断碰撞到的对象是不是 Player（玩家）类的实例
	return player_checker.get_collider() is Player


# 函数：处理物理帧的核心逻辑（每帧都在执行，根据当前状态决定怎么移动）
func tick_physics(state: State, delta: float) -> void:
	match state: # 使用 match 语句（类似于其他语言的 switch）匹配当前状态
		State.IDLE, State.HURT, State.DYING:
			# 如果是待机、受伤、死亡状态，速度设为 0，原地不动（move 是父类定义的方法）
			move(0.0, delta)
			
		State.WALK:
			# 如果是巡逻行走状态，以最大速度的 1/3 进行移动
			move(max_speed / 3, delta)
			
		State.RUN:
			# 如果是奔跑状态：先检查前面是不是撞墙了，或者前面是不是悬崖（没有地面）
			if wall_checker.is_colliding() or not floor_checker.is_colliding():
				# 满足其一就转身：如果是向左，就改向右；反之同理
				if direction == Direction.LEFT:
					direction = Direction.RIGHT
				else: 
					direction = Direction.LEFT
			
			# 以最大速度全速移动（追逐玩家）
			move(max_speed, delta)
			
			# 如果在奔跑追逐时依然能看到玩家，就不断刷新/重置冷静计时器（防止它在追逐时倒计时结束）
			if can_see_player():
				calm_down_timer.start()
		

# 函数：决定下一帧应该切换到什么状态（状态机的条件判断中心）
func get_next_state(state: State) -> int:
	# 核心特权 1：如果血量为 0
	if stats.health == 0:
		# 如果当前已经是 DYING 状态，就保持不变（KEEP_CURRENT）；否则切换到 DYING 状态
		return StateMachine.KEEP_CURRENT if state == State.DYING else State.DYING
	
	# 核心特权 2：如果有未处理的伤害，立刻进入受伤（HURT）状态
	if pending_damage:
		return State.HURT
	
	# 常规状态转换逻辑
	match state:
		State.IDLE:
			if can_see_player(): # 待机时看到玩家 -> 变成奔跑追逐
				return State.RUN
			if state_machine.state_time > 2: # 如果发呆时间超过 2 秒 -> 变成巡逻行走
				return State.WALK
				
		State.WALK:
			if can_see_player(): # 行走时看到玩家 -> 变成奔跑追逐
				return State.RUN
			# 行走时碰到墙壁或走到悬崖边缘 -> 停下来变成待机（并在待机进入时转身）
			if wall_checker.is_colliding() or not floor_checker.is_colliding():
				return State.IDLE
				
		State.RUN:
			# 如果看不见玩家了，且冷静计时器也停了（说明脱离仇恨有一段时间了）-> 降级为行走
			if not can_see_player() and calm_down_timer.is_stopped():
				return State.WALK
				
		State.HURT:
			# 如果受伤动画播完了（受击僵直结束）-> 转换为奔跑状态（反击玩家）
			if not animation_player.is_playing():
				return State.RUN
				
	# 如果以上条件都不满足，保持当前状态不变
	return StateMachine.KEEP_CURRENT


# 函数：状态切换瞬间触发的初始化逻辑（比如换动画、扣血、加击退）
func transition_state(from: State, to: State) -> void:
	#用于在控制台打印状态切换日志，方便调试
	#print("[%s] %s => %s" % [
		#Engine.get_physics_frames(),
		#State.keys()[from] if from != -1 else "<START>",
		#State.keys()[to],
	#])
	
	match to: # 根据“即将进入”的状态执行一次性初始化
		State.IDLE:
			animation_player.play("idle") # 播放待机动画
			# 细节处理：如果是因为撞墙而停下进入 IDLE 的，在这里顺便完成转身
			if wall_checker.is_colliding():
				if direction == Direction.LEFT:
					direction = Direction.RIGHT
				else: direction = Direction.LEFT
				
		State.WALK:
			animation_player.play("walk") # 播放行走动画
			# 细节处理：如果是因为走到悬崖边停下变行走，立刻转身并强制刷新射线检测
			if not floor_checker.is_colliding():
				if direction == Direction.LEFT:
					direction = Direction.RIGHT
				else: direction = Direction.LEFT
				floor_checker.force_raycast_update() # 强制刷新射线，防止一帧的延迟导致逻辑出错
				
		State.RUN:
			animation_player.play("run") # 播放奔跑动画
			
		State.HURT:
			animation_player.play("hit") # 播放受击动画
			SoundManager.play_sfx("BoarHurt", 0)
			
			# 扣除血量：当前血量减去等待处理的伤害值
			stats.health -= pending_damage.amount
			
			# 计算击退方向：从伤害来源（比如玩家）的位置指向敌人当前的位置
			var dir := pending_damage.source.global_position.direction_to(global_position)
			velocity = dir * KNOCKBACK_AMOUNT # 给敌人一个向后的物理速度（击退效果）
			
			# 根据击退方向调整脸朝向，让敌人面向伤害来源（通常是面向玩家受击）
			if dir.x > 0:
				direction = Direction.LEFT
			else:
				direction = Direction.RIGHT
				
			# 伤害处理完毕，清空等待队列，防止重复扣血
			pending_damage = null
			
		State.DYING:
			animation_player.play("die") # 播放死亡动画

# 信号回调函数：当敌人的受伤判定区（HURTBOX）检测到玩家的攻击判定区（HITBOX）时触发
func _on_hurtbox_hurt(hitbox: Hitbox) -> void:
	pending_damage = Damage.new()         # 实例化一个新的伤害数据对象
	pending_damage.amount = 1             # 设定伤害量为 1
	pending_damage.source = hitbox.owner # 记录伤害源头是谁（通常是玩家 Player 节点）
