.global _start

.text

_start:
  mov %rsp, %rbx            # save initial stack pointer (argc at [rbx])
  pop %r12                  # argc
  mov %rsp, %r13            # argv
  lea 8(%rsp,%r12,8), %r14  # envp
  xor %rbp, %rbp
  and $-16, %rsp
  mov %rbx, %rdi
  mov %r12, %rsi            # argc passed explicitly; [rbx] may be clobbered by this call
  call __init_tls           # install %fs (TLS) before main
  mov %r12, %rdi
  mov %r13, %rsi
  mov %r14, %rdx
  call main
  mov %rax, %rdi           # exit status = main's return value
  call exit                # exit() calls __stdio_cleanup then exit_group
  # noreturn
