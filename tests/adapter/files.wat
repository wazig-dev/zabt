;; Calls the preview1 adapter with files, for `zig build adapter-regression`.
;;
;; `_start` runs it with the command adapter, and `files.test` with the
;; reactor adapter. The result is the number of the first check that failed, or 0.
;; Fd 3 has to be a directory for the files, fds 4 to 43 the one with this
;; file, and fd 44 `/dev`. There is no `cabi_realloc`, so the adapter gets its
;; memory from the fallback of `zabt component new`.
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
  (import "wasi_snapshot_preview1" "fd_prestat_get"
    (func $fd_prestat_get (param i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_prestat_dir_name"
    (func $fd_prestat_dir_name (param i32 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "poll_oneoff"
    (func $poll_oneoff (param i32 i32 i32 i32) (result i32)))
  (import "wasi_snapshot_preview1" "clock_time_get"
    (func $clock_time_get (param i32 i64 i32) (result i32)))
  (import "wasi_snapshot_preview1" "fd_read"
    (func $fd_read (param i32 i32 i32 i32) (result i32)))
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
  ;; 0: iovecs, 32: result, 40: new fd, 64: fdstat, 128 and 192: filestats,
  ;; 256: subscriptions, 512: events
  (data (i32.const 1024) "a.txtb.txt")
  (data (i32.const 1034) "caf\e9")
  (data (i32.const 1040) "12345xxyzw!")
  (data (i32.const 1056) "d/subef")
  (data (i32.const 1064) "files.wat")
  (data (i32.const 1073) "full")

  (global $failed (mut i32) (i32.const 0))

  (func $check (param $number i32) (param $ok i32)
    (if (i32.and (i32.eqz (global.get $failed)) (i32.eqz (local.get $ok)))
      (then (global.set $failed (local.get $number)))))

  ;; Opens the file whose name is at `path` for reading and writing.
  (func $open (param $path i32) (param $oflags i32) (param $fdflags i32) (result i32)
    (call $open_for (i64.const 0x42) (local.get $path) (local.get $oflags) (local.get $fdflags)))

  ;; The same for reading (rights 2) or writing (0x40).
  (func $open_for (param $rights i64) (param $path i32) (param $oflags i32) (param $fdflags i32) (result i32)
    (call $check (i32.const 1)
      (i32.eqz (call $path_open (i32.const 3) (i32.const 0) (local.get $path) (i32.const 5)
        (local.get $oflags) (local.get $rights) (i64.const 0) (local.get $fdflags) (i32.const 40))))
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

  (func $check_flags (param $number i32) (param $fd i32) (param $expected i32)
    (call $check (local.get $number) (i32.eqz (call $fd_fdstat_get (local.get $fd) (i32.const 64))))
    (call $check (local.get $number) (i32.eq (i32.load16_u (i32.const 66)) (local.get $expected))))

  ;; FD_READ (2) and FD_WRITE (0x40), from which wasi-libc gets the access mode.
  (func $check_access (param $number i32) (param $fd i32) (param $expected i32)
    (call $check (local.get $number) (i32.eqz (call $fd_fdstat_get (local.get $fd) (i32.const 64))))
    (call $check (local.get $number)
      (i32.eq (i32.and (i32.load (i32.const 72)) (i32.const 0x42)) (local.get $expected))))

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

  ;; NONBLOCK (4) is only reported. Without APPEND (1), a file is still written at its position.
  (func $test_nonblock (local $fd i32) (local $other i32)
    (local.set $fd (call $open (i32.const 1029) (i32.const 9) (i32.const 4))) ;; CREAT, TRUNC
    (call $check_flags (i32.const 230) (local.get $fd) (i32.const 4))
    (call $write (i32.const 231) (local.get $fd) (i32.const 1040) (i32.const 8))
    (call $seek_to_start (local.get $fd))
    (call $write (i32.const 232) (local.get $fd) (i32.const 1049) (i32.const 1))
    (call $check_position (i32.const 233) (local.get $fd) (i64.const 1))
    (call $check_content (i32.const 234) (local.get $fd) (i64.const 0) (i64.const 0x7978783534333277)) ;; w2345xxy
    (call $check (i32.const 235) (i32.eqz (call $fd_fdstat_set_flags (local.get $fd) (i32.const 0))))
    (call $check_flags (i32.const 236) (local.get $fd) (i32.const 0))
    (call $check (i32.const 237) (i32.eqz (call $fd_fdstat_set_flags (local.get $fd) (i32.const 5))))
    (call $check_flags (i32.const 238) (local.get $fd) (i32.const 5))
    (call $write (i32.const 239) (local.get $fd) (i32.const 1049) (i32.const 1))
    (call $check_position (i32.const 240) (local.get $fd) (i64.const 9))
    ;; The flags belong to the descriptor, and move with it.
    (local.set $other (call $open (i32.const 1029) (i32.const 0) (i32.const 0)))
    (call $check_flags (i32.const 241) (local.get $other) (i32.const 0))
    (call $check (i32.const 242) (i32.eqz (call $fd_renumber (local.get $fd) (local.get $other))))
    (call $check_flags (i32.const 243) (local.get $other) (i32.const 5))
    (call $check (i32.const 244) (i32.eqz (call $fd_close (local.get $other)))))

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
    (call $check (i32.const 42) (i32.eqz (call $fd_renumber (i32.const 2) (i32.const 2))))
    ;; The next file gets the closed fd. It stays open until `$test_close_stdio`.
    (call $check (i32.const 43)
      (i32.eq (call $open (i32.const 1024) (i32.const 0) (i32.const 0)) (i32.const 1))))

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

  ;; A descriptor that was opened only for writing or reading: EBADF.
  (func $test_access_modes (local $fd i32)
    (local.set $fd (call $open_for (i64.const 0x40) (i32.const 1024) (i32.const 9) (i32.const 0)))
    (call $check_access (i32.const 113) (local.get $fd) (i32.const 0x40))
    (call $write (i32.const 100) (local.get $fd) (i32.const 1040) (i32.const 5))
    (call $seek_to_start (local.get $fd))
    (call $check (i32.const 101)
      (i32.eq (call $fd_read (local.get $fd) (i32.const 0) (i32.const 1) (i32.const 32)) (i32.const 8)))
    (call $check (i32.const 102)
      (i32.eq (call $fd_pread (local.get $fd) (i32.const 0) (i32.const 1) (i64.const 0) (i32.const 32)) (i32.const 8)))
    (call $check (i32.const 103) (i32.eqz (call $fd_close (local.get $fd))))
    ;; With APPEND, and with nothing to write.
    (local.set $fd (call $open_for (i64.const 2) (i32.const 1024) (i32.const 0) (i32.const 1)))
    (call $check_access (i32.const 114) (local.get $fd) (i32.const 2))
    (call $check (i32.const 104)
      (i32.eq (call $fd_write (local.get $fd) (i32.const 0) (i32.const 1) (i32.const 32)) (i32.const 8)))
    (call $check (i32.const 105) (i32.eqz (call $fd_fdstat_set_flags (local.get $fd) (i32.const 0))))
    (call $check (i32.const 106)
      (i32.eq (call $fd_write (local.get $fd) (i32.const 0) (i32.const 0) (i32.const 32)) (i32.const 8)))
    (call $check (i32.const 107)
      (i32.eq (call $fd_pwrite (local.get $fd) (i32.const 0) (i32.const 1) (i64.const 0) (i32.const 32)) (i32.const 8)))
    (call $iovec (i32.const 48) (i32.const 8))
    (call $check (i32.const 108)
      (i32.eqz (call $fd_read (local.get $fd) (i32.const 0) (i32.const 1) (i32.const 32))))
    (call $check (i32.const 109) (i32.eq (i32.load (i32.const 32)) (i32.const 5)))
    (call $check (i32.const 110) (i32.eqz (call $fd_close (local.get $fd))))
    ;; As in Wasmtime's preview1, reading also works without any rights.
    (local.set $fd (call $open_for (i64.const 0) (i32.const 1024) (i32.const 0) (i32.const 0)))
    (call $check_access (i32.const 115) (local.get $fd) (i32.const 2))
    (call $check (i32.const 111)
      (i32.eqz (call $fd_read (local.get $fd) (i32.const 0) (i32.const 1) (i32.const 32))))
    (call $check (i32.const 112) (i32.eqz (call $fd_close (local.get $fd))))
    (local.set $fd (call $open (i32.const 1024) (i32.const 0) (i32.const 0)))
    (call $check_access (i32.const 116) (local.get $fd) (i32.const 0x42))
    (call $check (i32.const 117) (i32.eqz (call $fd_close (local.get $fd)))))

  ;; More files than fit into the adapter's first table.
  (func $test_many_files (local $first i32) (local $i i32) (local $fd i32)
    (local.set $first (call $open (i32.const 1024) (i32.const 9) (i32.const 0)))
    (local.set $i (i32.const 1))
    (loop $next
      (local.set $fd (call $open (i32.const 1024) (i32.const 0) (i32.const 0)))
      (call $check (i32.const 120) (i32.eq (local.get $fd) (i32.add (local.get $first) (local.get $i))))
      (local.set $i (i32.add (local.get $i) (i32.const 1)))
      (br_if $next (i32.lt_u (local.get $i) (i32.const 300))))
    (call $write (i32.const 121) (local.get $fd) (i32.const 1040) (i32.const 8))
    (call $check_position (i32.const 122) (local.get $fd) (i64.const 8))
    (call $check_position (i32.const 123) (i32.sub (local.get $fd) (i32.const 1)) (i64.const 0))
    (call $check_position (i32.const 124) (local.get $first) (i64.const 0))
    (call $check_content (i32.const 125) (local.get $first) (i64.const 0) (i64.const 0x7978783534333231))
    ;; From one table to the other.
    (call $check (i32.const 126) (i32.eqz (call $fd_renumber (local.get $fd) (local.get $first))))
    (call $check_position (i32.const 127) (local.get $first) (i64.const 8))
    (call $check (i32.const 128) (i32.eq (call $fd_close (local.get $fd)) (i32.const 8)))
    (call $check (i32.const 129)
      (i32.eq (call $fd_close (i32.add (local.get $first) (i32.const 100000))) (i32.const 8)))
    (local.set $i (i32.const 299))
    (loop $next
      (local.set $i (i32.sub (local.get $i) (i32.const 1)))
      (call $check (i32.const 130) (i32.eqz (call $fd_close (i32.add (local.get $first) (local.get $i)))))
      (br_if $next (local.get $i))))

  ;; Writes a subscription for a clock (type 0), or for a descriptor that is read
  ;; from (1) or written to (2). `$poll` uses its index as the user data.
  (func $subscription (param $i i32) (param $type i32) (param $id i32) (param $timeout i64) (param $flags i32)
    (local $ptr i32)
    (local.set $ptr (i32.add (i32.const 256) (i32.mul (local.get $i) (i32.const 48))))
    (i64.store (local.get $ptr) (i64.extend_i32_u (local.get $i)))
    (i64.store offset=8 (local.get $ptr) (i64.extend_i32_u (local.get $type)))
    (i64.store offset=16 (local.get $ptr) (i64.extend_i32_u (local.get $id)))
    (i64.store offset=24 (local.get $ptr) (local.get $timeout))
    (i64.store offset=32 (local.get $ptr) (i64.const 0))
    (i64.store offset=40 (local.get $ptr) (i64.extend_i32_u (local.get $flags))))

  ;; `count` is the number of events, or -errno.
  (func $poll (param $number i32) (param $subscriptions i32) (param $count i32) (local $errno i32)
    (memory.fill (i32.const 512) (i32.const 0xaa) (i32.const 128))
    (local.set $errno
      (call $poll_oneoff (i32.const 256) (i32.const 512) (local.get $subscriptions) (i32.const 32)))
    (call $check (local.get $number)
      (i32.eq (local.get $count)
        (select (i32.load (i32.const 32)) (i32.sub (i32.const 0) (local.get $errno)) (i32.eqz (local.get $errno))))))

  (func $check_event (param $number i32) (param $i i32)
    (param $subscription i32) (param $type i32) (param $bytes i64) (param $flags i64) (local $ptr i32)
    (local.set $ptr (i32.add (i32.const 512) (i32.mul (local.get $i) (i32.const 32))))
    (call $check (local.get $number) (i64.eq (i64.load (local.get $ptr)) (i64.extend_i32_u (local.get $subscription))))
    (call $check (local.get $number) (i32.eqz (i32.load16_u offset=8 (local.get $ptr)))) ;; errno
    (call $check (local.get $number) (i32.eq (i32.load8_u offset=10 (local.get $ptr)) (local.get $type)))
    (call $check (local.get $number) (i64.eq (i64.load offset=16 (local.get $ptr)) (local.get $bytes)))
    (call $check (local.get $number) (i64.eq (i64.load offset=24 (local.get $ptr)) (local.get $flags))))

  (func $test_poll (local $fd i32) (local $now i64)
    (local.set $fd (call $open (i32.const 1024) (i32.const 9) (i32.const 0)))
    (call $write (i32.const 140) (local.get $fd) (i32.const 1040) (i32.const 8))
    ;; Only the clock with the shorter time.
    (call $check (i32.const 141) (i32.eqz (call $clock_time_get (i32.const 1) (i64.const 1) (i32.const 48))))
    (local.set $now (i64.load (i32.const 48)))
    (call $subscription (i32.const 0) (i32.const 0) (i32.const 1) (i64.const 3600000000000) (i32.const 0))
    (call $subscription (i32.const 1) (i32.const 0) (i32.const 0) (i64.const 20000000) (i32.const 0))
    (call $poll (i32.const 142) (i32.const 2) (i32.const 1))
    (call $check_event (i32.const 143) (i32.const 0) (i32.const 1) (i32.const 0) (i64.const 0) (i64.const 0))
    (call $check (i32.const 144) (i32.eqz (call $clock_time_get (i32.const 1) (i64.const 1) (i32.const 48))))
    (call $check (i32.const 145)
      (i64.ge_u (i64.sub (i64.load (i32.const 48)) (local.get $now)) (i64.const 20000000)))
    ;; Points in time: now for the monotonic clock, and 1970 for the other.
    (call $subscription (i32.const 1) (i32.const 0) (i32.const 1) (i64.load (i32.const 48)) (i32.const 1))
    (call $subscription (i32.const 2) (i32.const 0) (i32.const 0) (i64.const 5) (i32.const 1))
    (call $poll (i32.const 146) (i32.const 3) (i32.const 2))
    (call $check_event (i32.const 147) (i32.const 0) (i32.const 1) (i32.const 0) (i64.const 0) (i64.const 0))
    (call $check_event (i32.const 148) (i32.const 1) (i32.const 2) (i32.const 0) (i64.const 0) (i64.const 0))
    ;; Files are always ready. This one is at its end, and then 3 bytes before it.
    (call $subscription (i32.const 1) (i32.const 1) (local.get $fd) (i64.const 0) (i32.const 0))
    (call $subscription (i32.const 2) (i32.const 2) (local.get $fd) (i64.const 0) (i32.const 0))
    (call $poll (i32.const 149) (i32.const 3) (i32.const 2))
    (call $check_event (i32.const 150) (i32.const 0) (i32.const 1) (i32.const 1) (i64.const 0) (i64.const 1))
    (call $check_event (i32.const 151) (i32.const 1) (i32.const 2) (i32.const 2) (i64.const 1) (i64.const 0))
    (call $check (i32.const 152)
      (i32.eqz (call $fd_seek (local.get $fd) (i64.const 5) (i32.const 0) (i32.const 32))))
    (call $poll (i32.const 153) (i32.const 3) (i32.const 2))
    (call $check_event (i32.const 154) (i32.const 0) (i32.const 1) (i32.const 1) (i64.const 3) (i64.const 0))
    ;; Standard error can be written to, but not read from.
    (call $subscription (i32.const 1) (i32.const 2) (i32.const 2) (i64.const 0) (i32.const 0))
    (call $poll (i32.const 155) (i32.const 2) (i32.const 1))
    (call $check_event (i32.const 156) (i32.const 0) (i32.const 1) (i32.const 2) (i64.const 1) (i64.const 0))
    (call $subscription (i32.const 1) (i32.const 1) (i32.const 2) (i64.const 0) (i32.const 0))
    (call $poll (i32.const 157) (i32.const 2) (i32.const -8))
    ;; Standard input is ready, because it has data or is at its end.
    (call $subscription (i32.const 1) (i32.const 1) (i32.const 0) (i64.const 0) (i32.const 0))
    (call $poll (i32.const 158) (i32.const 2) (i32.const 1))
    (call $check_event (i32.const 159) (i32.const 0) (i32.const 1) (i32.const 1) (i64.const 1) (i64.const 0))
    ;; A preopen, a closed descriptor, a clock and a type that do not exist, and nothing.
    (call $subscription (i32.const 1) (i32.const 1) (i32.const 3) (i64.const 0) (i32.const 0))
    (call $poll (i32.const 160) (i32.const 2) (i32.const -8))
    (call $check (i32.const 161) (i32.eqz (call $fd_close (local.get $fd))))
    (call $subscription (i32.const 1) (i32.const 1) (local.get $fd) (i64.const 0) (i32.const 0))
    (call $poll (i32.const 162) (i32.const 2) (i32.const -8))
    (call $subscription (i32.const 1) (i32.const 0) (i32.const 2) (i64.const 0) (i32.const 0))
    (call $poll (i32.const 163) (i32.const 2) (i32.const -28))
    (call $subscription (i32.const 1) (i32.const 3) (i32.const 0) (i64.const 0) (i32.const 0))
    (call $poll (i32.const 164) (i32.const 2) (i32.const -28))
    (call $poll (i32.const 165) (i32.const 0) (i32.const -28)))

  ;; So many that their list does not fit into the adapter's page. All are clocks
  ;; without a timeout. Only the first time needs more memory.
  (func $test_poll_many (local $ptr i32) (local $size i32)
    (local.set $ptr (i32.shl (memory.grow (i32.const 10)) (i32.const 16)))
    (call $check (i32.const 170)
      (i32.eqz (call $poll_oneoff (local.get $ptr) (i32.add (local.get $ptr) (i32.const 384000)) (i32.const 8000) (i32.const 32))))
    (call $check (i32.const 171) (i32.eq (i32.load (i32.const 32)) (i32.const 8000)))
    (local.set $size (memory.size))
    (call $check (i32.const 172)
      (i32.eqz (call $poll_oneoff (local.get $ptr) (i32.add (local.get $ptr) (i32.const 384000)) (i32.const 8000) (i32.const 32))))
    (call $check (i32.const 173) (i32.eq (memory.size) (local.get $size))))

  ;; More preopens than fit into the adapter's first page: `/1` to `/40`.
  (func $test_folders
    (call $check (i32.const 180) (i32.eqz (call $fd_prestat_get (i32.const 43) (i32.const 48))))
    (call $check (i32.const 181) (i64.eq (i64.load (i32.const 48)) (i64.const 0x300000000)))
    (call $check (i32.const 182)
      (i32.eqz (call $fd_prestat_dir_name (i32.const 43) (i32.const 48) (i32.const 3))))
    (call $check (i32.const 183) (i32.eq (i32.load (i32.const 48)) (i32.const 0x30342f))) ;; "/40"
    (call $check (i32.const 184) (i32.eq (call $fd_prestat_get (i32.const 45) (i32.const 48)) (i32.const 8)))
    (call $check (i32.const 185) (i32.eqz (call $path_filestat_get
      (i32.const 43) (i32.const 0) (i32.const 1064) (i32.const 9) (i32.const 128)))))

  ;; To a descriptor that is not open, in the table that the adapter only gets
  ;; for this. The limit is 3 + 42 preopens + 4224.
  (func $test_renumber_far (local $fd i32)
    (local.set $fd (call $open (i32.const 1024) (i32.const 0) (i32.const 0)))
    (call $check (i32.const 190) (i32.eqz (call $fd_renumber (local.get $fd) (i32.const 512))))
    (call $check (i32.const 191) (i32.eq (call $fd_close (local.get $fd)) (i32.const 8)))
    (call $check_position (i32.const 192) (i32.const 512) (i64.const 0))
    (call $check (i32.const 193) (i32.eq (call $fd_renumber (i32.const 512) (i32.const 4269)) (i32.const 8)))
    (call $check (i32.const 194) (i32.eq (call $fd_renumber (i32.const 512) (i32.const -1)) (i32.const 8)))
    (call $check (i32.const 195) (i32.eqz (call $fd_renumber (i32.const 512) (i32.const 4268))))
    (call $check (i32.const 196) (i32.eqz (call $fd_close (i32.const 4268))))
    (call $check (i32.const 197) (i32.eq (call $fd_close (i32.const 512)) (i32.const 8))))

  ;; Writing to `/dev/full` is ENOSPC. Only Linux has it.
  (func $test_full_disk (local $fd i32)
    (if (i32.eqz (call $path_open (i32.const 44) (i32.const 0) (i32.const 1073) (i32.const 4)
        (i32.const 0) (i64.const 0x40) (i64.const 0) (i32.const 0) (i32.const 40)))
      (then
        (local.set $fd (i32.load (i32.const 40)))
        (call $check_access (i32.const 200) (local.get $fd) (i32.const 0x40))
        (call $iovec (i32.const 65536) (i32.const 5000))
        (call $check (i32.const 201)
          (i32.eq (call $fd_write (local.get $fd) (i32.const 0) (i32.const 1) (i32.const 32)) (i32.const 51)))
        (call $check (i32.const 202) (i32.eq
          (call $fd_pwrite (local.get $fd) (i32.const 0) (i32.const 1) (i64.const 0) (i32.const 32))
          (i32.const 51)))
        (call $check (i32.const 203) (i32.eqz (call $fd_close (local.get $fd)))))))

  (func $check_no_position (param $number i32) (param $fd i32) (param $errno i32)
    (call $check (local.get $number)
      (i32.eq (call $fd_tell (local.get $fd) (i32.const 32)) (local.get $errno)))
    (call $check (local.get $number)
      (i32.eq (call $fd_seek (local.get $fd) (i64.const 0) (i32.const 1) (i32.const 32)) (local.get $errno))))

  ;; Standard streams have no position, which is ESPIPE and not EBADF.
  (func $test_stdio_position
    (call $check_no_position (i32.const 205) (i32.const 0) (i32.const 70))
    (call $check_no_position (i32.const 206) (i32.const 1) (i32.const 70))
    (call $check_no_position (i32.const 207) (i32.const 2) (i32.const 70)))

  ;; Closed standard streams are EBADF. A file can still replace them, and the
  ;; next files that are opened get their descriptors.
  (func $test_close_stdio (local $fd i32)
    (local.set $fd (call $open (i32.const 1024) (i32.const 0) (i32.const 0)))
    (call $check (i32.const 210) (i32.eqz (call $fd_close (i32.const 0))))
    (call $check (i32.const 211) (i32.eq (call $fd_close (i32.const 0)) (i32.const 8)))
    (call $check_no_position (i32.const 208) (i32.const 0) (i32.const 8))
    (call $check (i32.const 212) (i32.eq (call $fd_fdstat_get (i32.const 0) (i32.const 64)) (i32.const 8)))
    (call $subscription (i32.const 0) (i32.const 1) (i32.const 0) (i64.const 0) (i32.const 0))
    (call $poll (i32.const 213) (i32.const 1) (i32.const -8))
    (call $check (i32.const 214) (i32.eqz (call $fd_close (i32.const 2))))
    (call $iovec (i32.const 1040) (i32.const 1))
    (call $check (i32.const 215)
      (i32.eq (call $fd_write (i32.const 2) (i32.const 0) (i32.const 1) (i32.const 32)) (i32.const 8)))
    (call $check (i32.const 216) (i32.eq (call $fd_renumber (i32.const 2) (i32.const 2)) (i32.const 8)))
    (call $check (i32.const 217) (i32.eqz (call $fd_renumber (local.get $fd) (i32.const 2))))
    (call $write (i32.const 218) (i32.const 2) (i32.const 1040) (i32.const 1))
    (call $check (i32.const 219) (i32.eqz (call $fd_close (i32.const 2))))
    ;; Free are 0, 2 and `fd`, from which the file was moved. With APPEND.
    (call $check (i32.const 220) (i32.eqz (call $open (i32.const 1024) (i32.const 0) (i32.const 1))))
    (call $check (i32.const 221) (call $has_append_flag (i32.const 0)))
    (call $check_position (i32.const 222) (i32.const 0) (i64.const 0))
    (call $check (i32.const 223) (i32.eqz (call $fd_close (i32.const 1))))
    (call $check (i32.const 224)
      (i32.eq (call $open (i32.const 1024) (i32.const 0) (i32.const 0)) (i32.const 1)))
    (call $write (i32.const 225) (i32.const 1) (i32.const 1040) (i32.const 8))
    (call $check_content (i32.const 226) (i32.const 0) (i64.const 0) (i64.const 0x7978783534333231))
    (call $check (i32.const 227)
      (i32.eq (call $open (i32.const 1024) (i32.const 0) (i32.const 0)) (i32.const 2)))
    (call $check (i32.const 228) (i32.eqz (call $has_append_flag (i32.const 2))))
    (call $check (i32.const 229)
      (i32.eq (call $open (i32.const 1024) (i32.const 0) (i32.const 0)) (local.get $fd))))

  (func $test (export "zabt:adapter-test/files#test") (result i32)
    ;; First, because other tests put files in the place of standard streams.
    (call $test_stdio_position)
    (call $test_append)
    (call $test_nonblock)
    (call $test_renumber)
    (call $test_renumber_far)
    (call $test_inode_numbers)
    (call $test_large_writes)
    (call $test_path)
    (call $test_error_codes)
    (call $test_access_modes)
    (call $test_many_files)
    (call $test_poll)
    (call $test_poll_many)
    (call $test_folders)
    (call $test_full_disk)
    (call $test_close_stdio)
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
