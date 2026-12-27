;; wit-component's name for an `async` lift without a callback. The function
;; also polls an empty waitable set through wit-component's `$root` names.
(module
  (import "[export]local:p/run@0.1.0" "[task-return]run" (func $task-return (param i32)))
  (import "$root" "[waitable-set-new]" (func $set-new (result i32)))
  (import "$root" "[waitable-set-poll]" (func $set-poll (param i32 i32) (result i32)))
  (import "$root" "[waitable-set-wait]" (func $set-wait (param i32 i32) (result i32)))
  (import "$root" "[waitable-set-drop]" (func $set-drop (param i32)))
  (memory (export "memory") 1)
  (func (export "[async-lift-stackful]local:p/run@0.1.0#run") (local $set i32)
    (local.set $set (call $set-new))
    (call $task-return (call $set-poll (local.get $set) (i32.const 16)))
    (call $set-drop (local.get $set)))
)
