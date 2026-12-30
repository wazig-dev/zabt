;; Calls the preview1 adapter with files, for `zig build adapter-regression`.
;;
;; `_start` runs it with the command adapter, and `files.test` with the
;; reactor adapter. The result is the number of the first check that failed, or 0.
;; Fd 3 has to be a directory for the files. There is no `cabi_realloc`, so the
;; adapter gets its memory from the fallback of `zabt component new`.
(module
  (import "wasi_snapshot_preview1" "path_open"
    (func $path_open (param i32 i32 i32 i32 i32 i64 i64 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "path_filestat_get"
    (func $path_filestat_get (param i32 i32 i32 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "path_create_directory"
    (func $path_create_directory (param i32 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "path_remove_directory"
    (func $path_remove_directory (param i32 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "path_unlink_file"
    (func $path_unlink_file (param i32 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "path_rename"
    (func $path_rename (param i32 i32 i32 i32 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_write"
    (func $fd_write (param i32 i32 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_pwrite"
    (func $fd_pwrite (param i32 i32 i32 i64 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_pread"
    (func $fd_pread (param i32 i32 i32 i64 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_seek"
    (func $fd_seek (param i32 i64 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_tell"
    (func $fd_tell (param i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_close"
    (func $fd_close (param i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_renumber"
    (func $fd_renumber (param i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_fdstat_get"
    (func $fd_fdstat_get (param i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_fdstat_set_flags"
    (func $fd_fdstat_set_flags (param i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_filestat_get"
    (func $fd_filestat_get (param i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "args_sizes_get"
    (func $args_sizes_get (param i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "proc_exit"
    (func $proc_exit (param i32)))

  (memory (export "memory") 3)
  ;; 0: iovecs, 32: result, 40: new fd, 64: fdstat, 128 and 192: filestats
  (data (i32.const 1024) "a.txtb.txt")
  (data (i32.const 1034) "caf\e9")
  (data (i32.const 1040) "12345xxyzw!")
  (data (i32.const 1056) "d/subef")

  (global $failed (mut i32) (i32.const 0))

  (func $check (param $number i32) (param $ok i32)
    (if (i32.and (i32.eqz (global.get $failed)) (i32.eqz (local.get $ok)))
      (then (global.set $failed (local.get $number)))))

  ;; Opens the file whose name is at `path` for reading and writing.
  (func $open (param $path i32) (param $oflags i32) (param $fdflags i32) (result i32)
    (call $check (i32.const 1)
      (i32.eqz (call $path_open (i32.const 3) (i32.const 0) (local.get $path) (i32.const 5)
        (local.get $oflags) (i64.const 0x42) (i64.const 0) (local.get $fdflags) (i32.const 40))))
    (i32.load (i32.const 40)))

  (func $iovec (param $ptr i32) (param $len i32)
    (i32.store (i32.const 0) (local.get $ptr))
    (i32.store (i32.const 4) (local.get $len)))

  (func $write (param $number i32) (param $fd i32) (param $ptr i32) (param $len i32)
    (call $iovec (local.get $ptr) (local.get $len))
    (call $check (local.get $number)
      (i32.eqz (call $fd_write (local.get $fd) (i32.const 0) (i32.const 1) (i32.const 32))))
    (call $check (local.get $number) (i32.eq (i32.load (i32.const 32)) (local.get $len))))

  (func $seek_to_start (param $fd i32)
    (call $check (i32.const 2)
      (i32.eqz (call $fd_seek (local.get $fd) (i64.const 0) (i32.const 0) (i32.const 32)))))

  (func $check_position (param $number i32) (param $fd i32) (param $position i64)
    (call $check (local.get $number) (i32.eqz (call $fd_tell (local.get $fd) (i32.const 32))))
    (call $check (local.get $number) (i64.eq (i64.load (i32.const 32)) (local.get $position))))

  ;; Checks 8 bytes of the file.
  (func $check_content (param $number i32) (param $fd i32) (param $offset i64) (param $expected i64)
    (call $iovec (i32.const 48) (i32.const 8))
    (call $check (local.get $number)
      (i32.eqz (call $fd_pread (local.get $fd) (i32.const 0) (i32.const 1) (local.get $offset) (i32.const 32))))
    (call $check (local.get $number) (i32.eq (i32.load (i32.const 32)) (i32.const 8)))
    (call $check (local.get $number) (i64.eq (i64.load (i32.const 48)) (local.get $expected))))

  (func $has_append_flag (param $fd i32) (result i32)
    (call $check (i32.const 3) (i32.eqz (call $fd_fdstat_get (local.get $fd) (i32.const 64))))
    (i32.and (i32.load16_u (i32.const 66)) (i32.const 1)))

  (func $test_append (local $fd i32)
    (local.set $fd (call $open (i32.const 1024) (i32.const 9) (i32.const 0))) ;; CREAT, TRUNC
    (call $check (i32.const 10) (i32.eqz (call $has_append_flag (local.get $fd))))
    (call $write (i32.const 11) (local.get $fd) (i32.const 1040) (i32.const 5))
    (call $check (i32.const 12) (i32.eqz (call $fd_close (local.get $fd))))

    (local.set $fd (call $open (i32.const 1024) (i32.const 0) (i32.const 1))) ;; APPEND
    (call $check (i32.const 13) (call $has_append_flag (local.get $fd)))
    (call $write (i32.const 14) (local.get $fd) (i32.const 1045) (i32.const 2))
    (call $check_position (i32.const 15) (local.get $fd) (i64.const 7))
    (call $seek_to_start (local.get $fd))
    (call $write (i32.const 16) (local.get $fd) (i32.const 1047) (i32.const 1))
    (call $check_position (i32.const 17) (local.get $fd) (i64.const 8))
    (call $check_content (i32.const 18) (local.get $fd) (i64.const 0) (i64.const 0x7978783534333231)) ;; 12345xxy

    ;; The offset of `fd_pwrite` still counts.
    (call $iovec (i32.const 1048) (i32.const 1))
    (call $check (i32.const 19)
      (i32.eqz (call $fd_pwrite (local.get $fd) (i32.const 0) (i32.const 1) (i64.const 1) (i32.const 32))))
    (call $check_position (i32.const 20) (local.get $fd) (i64.const 8))

    (call $check (i32.const 21) (i32.eqz (call $fd_fdstat_set_flags (local.get $fd) (i32.const 0))))
    (call $check (i32.const 22) (i32.eqz (call $has_append_flag (local.get $fd))))
    (call $seek_to_start (local.get $fd))
    (call $write (i32.const 23) (local.get $fd) (i32.const 1049) (i32.const 1))
    (call $check_position (i32.const 24) (local.get $fd) (i64.const 1))
    (call $check_content (i32.const 25) (local.get $fd) (i64.const 0) (i64.const 0x7978783534337a77)) ;; wz345xxy
    (call $check (i32.const 26) (i32.eqz (call $fd_fdstat_set_flags (local.get $fd) (i32.const 1))))
    (call $check (i32.const 27) (i32.eq (call $fd_fdstat_set_flags (i32.const 1) (i32.const 1)) (i32.const 8)))
    (call $check (i32.const 28) (i32.eqz (call $fd_close (local.get $fd)))))

  (func $test_renumber (local $a i32) (local $b i32)
    (local.set $a (call $open (i32.const 1024) (i32.const 0) (i32.const 1)))
    (local.set $b (call $open (i32.const 1029) (i32.const 9) (i32.const 0)))
    (call $seek_to_start (local.get $a))
    ;; Fd `b` is `a.txt` now, with its flags.
    (call $check (i32.const 30) (i32.eqz (call $fd_renumber (local.get $a) (local.get $b))))
    (call $check (i32.const 31) (i32.eq (call $fd_close (local.get $a)) (i32.const 8)))
    (call $write (i32.const 32) (local.get $b) (i32.const 1050) (i32.const 1))
    (call $check_position (i32.const 33) (local.get $b) (i64.const 9))
    ;; Then it replaces the standard output.
    (call $check (i32.const 34) (i32.eqz (call $fd_renumber (local.get $b) (i32.const 1))))
    (call $write (i32.const 35) (i32.const 1) (i32.const 1050) (i32.const 1))
    (call $check_position (i32.const 36) (i32.const 1) (i64.const 10))
    (call $check (i32.const 37) (i32.eqz (call $fd_renumber (i32.const 1) (i32.const 1))))
    (call $check (i32.const 38) (i32.eqz (call $fd_close (i32.const 1))))
    (call $check (i32.const 39)
      (i32.eq (call $fd_write (i32.const 1) (i32.const 0) (i32.const 1) (i32.const 32)) (i32.const 8)))
    ;; Preopens and the standard streams stay.
    (call $check (i32.const 40) (i32.eq (call $fd_renumber (i32.const 3) (local.get $a)) (i32.const 58)))
    (call $check (i32.const 41) (i32.eq (call $fd_renumber (i32.const 2) (local.get $a)) (i32.const 8)))
    (call $check (i32.const 42) (i32.eqz (call $fd_renumber (i32.const 2) (i32.const 2)))))

  (func $test_inode_numbers (local $fd i32)
    (call $check (i32.const 50) (i32.eqz (call $path_filestat_get
      (i32.const 3) (i32.const 0) (i32.const 1024) (i32.const 5) (i32.const 128))))
    (call $check (i32.const 51) (i32.eqz (call $path_filestat_get
      (i32.const 3) (i32.const 0) (i32.const 1029) (i32.const 5) (i32.const 192))))
    (call $check (i32.const 52) (i64.ne (i64.load (i32.const 136)) (i64.const 0)))
    (call $check (i32.const 53) (i64.ne (i64.load (i32.const 136)) (i64.load (i32.const 200))))
    (local.set $fd (call $open (i32.const 1024) (i32.const 0) (i32.const 0)))
    (call $check (i32.const 54) (i32.eqz (call $fd_filestat_get (local.get $fd) (i32.const 192))))
    (call $check (i32.const 55) (i64.eq (i64.load (i32.const 136)) (i64.load (i32.const 200))))
    (call $check (i32.const 56) (i64.eq (i64.load (i32.const 128)) (i64.load (i32.const 192))))
    (call $check (i32.const 57) (i32.eqz (call $fd_close (local.get $fd)))))

  ;; Preview2 only accepts 4096 bytes at once.
  (func $test_large_writes (local $fd i32) (local $i i32)
    (loop $next
      (i32.store (i32.add (i32.const 65536) (local.get $i)) (local.get $i))
      (local.set $i (i32.add (local.get $i) (i32.const 4)))
      (br_if $next (i32.lt_u (local.get $i) (i32.const 80000))))
    (local.set $fd (call $open (i32.const 1029) (i32.const 9) (i32.const 1)))
    (call $iovec (i32.const 65536) (i32.const 5000))
    (i64.store (i32.const 8) (i64.const 65536))
    (i32.store (i32.const 16) (i32.const 70536))
    (i32.store (i32.const 20) (i32.const 75000))
    (call $check (i32.const 60)
      (i32.eqz (call $fd_write (local.get $fd) (i32.const 0) (i32.const 3) (i32.const 32))))
    (call $check (i32.const 61) (i32.eq (i32.load (i32.const 32)) (i32.const 80000)))
    (call $check_position (i32.const 62) (local.get $fd) (i64.const 80000))
    (local.set $i (i32.const 0))
    (loop $next
      (call $check_content (i32.const 63) (local.get $fd) (i64.extend_i32_u (local.get $i))
        (i64.load (i32.add (i32.const 65536) (local.get $i))))
      (local.set $i (i32.add (local.get $i) (i32.const 8)))
      (br_if $next (i32.lt_u (local.get $i) (i32.const 80000))))
    (call $check (i32.const 64) (i32.eqz (call $fd_close (local.get $fd)))))

  ;; The host traps for a string that is not valid UTF-8.
  (func $test_path
    (call $check (i32.const 70)
      (i32.eq (call $path_open (i32.const 3) (i32.const 0) (i32.const 1034) (i32.const 4)
        (i32.const 0) (i64.const 2) (i64.const 0) (i32.const 0) (i32.const 40)) (i32.const 25))))

  (func $remove_folders
    (drop (call $path_remove_directory (i32.const 3) (i32.const 1056) (i32.const 5)))
    (drop (call $path_remove_directory (i32.const 3) (i32.const 1056) (i32.const 1)))
    (drop (call $path_remove_directory (i32.const 3) (i32.const 1061) (i32.const 1))))

  ;; The folders `d`, `d/sub` and `e`; `f` does not exist.
  (func $test_error_codes
    (call $remove_folders) ;; from a run that failed
    (call $check (i32.const 90) (i32.eqz (call $path_create_directory (i32.const 3) (i32.const 1056) (i32.const 1))))
    (call $check (i32.const 91) (i32.eqz (call $path_create_directory (i32.const 3) (i32.const 1056) (i32.const 5))))
    (call $check (i32.const 92) (i32.eqz (call $path_create_directory (i32.const 3) (i32.const 1061) (i32.const 1))))
    (call $check (i32.const 93)
      (i32.eq (call $path_create_directory (i32.const 3) (i32.const 1056) (i32.const 1)) (i32.const 20))) ;; EEXIST
    (call $check (i32.const 94)
      (i32.eq (call $path_unlink_file (i32.const 3) (i32.const 1062) (i32.const 1)) (i32.const 44))) ;; ENOENT
    (call $check (i32.const 95)
      (i32.eq (call $path_unlink_file (i32.const 3) (i32.const 1056) (i32.const 1)) (i32.const 31))) ;; EISDIR
    (call $check (i32.const 96)
      (i32.eq (call $path_remove_directory (i32.const 3) (i32.const 1056) (i32.const 1)) (i32.const 55))) ;; ENOTEMPTY
    (call $check (i32.const 97) (i32.eq
      (call $path_rename (i32.const 3) (i32.const 1061) (i32.const 1) (i32.const 3) (i32.const 1056) (i32.const 1))
      (i32.const 55)))
    (call $remove_folders))

  (func $test (export "zabt:adapter-test/files#test") (result i32)
    (call $test_append)
    (call $test_renumber)
    (call $test_inode_numbers)
    (call $test_large_writes)
    (call $test_path)
    (call $test_error_codes)
    (global.get $failed))

  ;; `build.zig` passes 150 arguments with 1000 bytes each. The adapter's
  ;; page is too small for them.
  (func $test_args
    (call $check (i32.const 80) (i32.eqz (call $args_sizes_get (i32.const 32) (i32.const 36))))
    (call $check (i32.const 81) (i32.eq (i32.load (i32.const 32)) (i32.const 151)))
    (call $check (i32.const 82) (i32.gt_u (i32.load (i32.const 36)) (i32.const 150150))))

  (func (export "_start")
    (call $test_args)
    (drop (call $test))
    (call $proc_exit (global.get $failed))))
