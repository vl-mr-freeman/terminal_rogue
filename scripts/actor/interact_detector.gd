class_name InteractDetector extends ActorDetector
## Интерактивный детектор игрока. Обнаруживает «интерактивности» — любые
## Area2D на слое interactive (пока это только терминал, в будущем что-то
## ещё), подсвечивает ближайшую и по команде игрока запускает interact().
##
## Расширяемость: любой интерактивный объект — это Area2D на слое
## interactive, у которого САМ ОБЪЕКТ (или его родитель) реализует методы:
##   interact()                 — вызывается при нажатии кнопки взаимодействия;
##   set_highlight(enabled)     — включить/выключить подсветку (контур).
## Детектор ничего не знает о конкретных объектах (никаких Terminal/Weapon)
## — только duck typing по этим методам. Проверки «подошёл ли игрок», радиусы
## и стены живут ЗДЕСЬ (зона детектора + ray_cast_collision_mask), а не в
## интерактивных объектах.

var _highlighted: Node = null


func _ready() -> void:
        super._ready()
        nearest_target_changed.connect(_on_nearest_changed)


func _physics_process(delta: float) -> void:
        super._physics_process(delta)
        # Объект мог погасить подсветку сам (терминал гасит контур, пока открыто
        # его меню): пока объект остаётся ближайшей интерактивностью — включаем
        # снова. Проверки «подошёл ли игрок» уже сделаны детекцией зоны.
        _set_highlight(_highlighted, true)


## Ближайшая интерактивность сменилась: переносим подсветку.
func _on_nearest_changed(target: Node2D) -> void:
        _set_highlight(_highlighted, false)
        _highlighted = _interactable_for(target)
        _set_highlight(_highlighted, true)


## Нажата кнопка взаимодействия: вызывает interact() у ближайшей
## интерактивности. Возвращает true, если вызывать было что.
func try_interact() -> bool:
        var interactable := _interactable_for(get_nearest_target())
        if interactable == null:
                return false
        interactable.call("interact")
        return true


## Объект, реализующий интерактивность, для обнаруженной зоны: сама зона
## (Area2D) или её родитель. Так можно навесить скрипт интерактивности
## и прямо на Area2D, и на корень сцены объекта.
func _interactable_for(target: Node2D) -> Node:
        if target == null or not is_instance_valid(target):
                return null
        if target.has_method("interact"):
                return target
        var parent := target.get_parent()
        if parent != null and parent.has_method("interact"):
                return parent
        return null


func _set_highlight(target: Node, enabled: bool) -> void:
        if target != null and is_instance_valid(target) and target.has_method("set_highlight"):
                target.call("set_highlight", enabled)
