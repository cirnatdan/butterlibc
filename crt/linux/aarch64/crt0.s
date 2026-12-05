.global _start

.text

_start:
  mov x19, sp              // save initial stack pointer (argc at [sp])
  ldr x20, [sp], #8        // x20 = argc; sp now points at argv[0]
  mov x21, sp              // x21 = argv
  add x22, sp, x20, lsl #3 // x22 = argv + argc*8
  add x22, x22, #8         // skip argv NULL terminator -> envp
  mov x29, xzr             // frame pointer = 0 (outermost frame)
  and sp, sp, #-16         // align stack to 16 bytes
  mov x0, x20              // argc  (1st arg)
  mov x1, x21              // argv  (2nd arg)
  mov x2, x22              // envp  (3rd arg)
  bl main                  // main(argc, argv, envp); return value in x0
  mov x8, #93              // SYS_exit
  svc #0                   // exit(main's return value)
