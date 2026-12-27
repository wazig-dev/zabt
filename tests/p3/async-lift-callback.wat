;; wit-component's names for an `async` lift with a callback. The export yields
;; once (code 1), so the host calls the callback, which returns the result.
(module
  (import "[export]local:p/run@0.1.0" "[task-return]run" (func $task-return (param i32)))
  (import "[export]$root" "[task-cancel]" (func $task-cancel))
  (func (export "[async-lift]local:p/run@0.1.0#run") (result i32) (i32.const 1))
  (func (export "[callback][async-lift]local:p/run@0.1.0#run") (param i32 i32 i32) (result i32)
    (call $task-return (i32.const 0))
    (i32.const 0))
)
