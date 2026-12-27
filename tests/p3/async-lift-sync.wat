;; An async function exported under its plain name is lifted synchronously and
;; returns its result directly.
(module
  (func (export "local:p/run@0.1.0#run") (result i32) (i32.const 0))
)
