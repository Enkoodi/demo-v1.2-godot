class_name StateMachine
extends Node # 挂载为 Player 或 Enemy 的子节点，充当其大脑组件

# 标记状态无需发生改变
const KEEP_CURRENT = -1

# 利用 Setter 确保状态切换的绝对原子性
var current_state: int = -1:
	set(v):
		# 在正式改写状态前，先把“旧状态”和“新意图”打包扔给宿主（如 Player）
		# 让宿主去执行诸如“播放新动画、清空旧计时器、施加起跳初速度”的一次性过渡逻辑
		owner.transition_state(current_state, v)
		
		current_state = v # 正式交接状态指针
		state_time = 0    # 新状态生命周期时钟瞬间清零，重新计时

# 记录当前状态已经持续运行了多少秒（可用于控制滑行时长、硬直无敌时间等）
var state_time: float


func _ready() -> void:
	# 强制等待父节点（宿主）的 _ready 彻底跑完，
	# 确保状态机初始化切换默认状态时，父节点的所有 @onready 组件（如 AnimationPlayer）已经充血完毕
	await owner.ready
	current_state = 0 # 宣告游戏开局，默认切入索引为 0 的状态（通常是 IDLE）


# 帧同步：完全契合物理步长（默认每秒 60 次）
func _physics_process(delta: float) -> void:
	# 为什么要用 while true？因为游戏世界瞬息万变。
	# 假设玩家在 RUNNING 状态下，这一帧【挨打了】同时【血量归零】：
	# 第一次循环：RUNNING -> 问宿主 -> 宿主判定 pending_damage 存在 -> 返回 HURT
	# 第二次循环：HURT -> 再问宿主 -> 宿主判定 health == 0 -> 返回 DYING
	# 状态机在一帧之内，不需要等待下一帧，瞬间完成双重跳转，直接卡死在 DYING，杜绝了“死人还能播受击硬直”的经典 Bug！
	while true:
		# 向上递交申请：让宿主根据当帧的输入（按键、射线、血量）裁定下一帧该去哪
		var next := owner.get_next_state(current_state) as int
		
		# 如果宿主返回 KEEP_CURRENT，说明当前状态极其稳定，立刻终止裁定流程
		if next == KEEP_CURRENT:
			break
		
		# 如果发生了状态更迭，直接赋值（并极其优雅地触发上面的 Setter 链条）
		current_state = next
	
	# 当上面的循环尘埃落定、状态完全卡死后，
	# 命令宿主按照最终确定的状态，去跑这一帧的物理位移（move_and_slide、重力叠加等）
	owner.tick_physics(current_state, delta)
	
	# 累加当前状态的存活寿命
	state_time += delta
