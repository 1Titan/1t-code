# sandbox

命令执行沙箱探测与包装。

- `sandbox.dart`：`Sandbox.detect()` 探测当前平台可用的隔离能力（如 Linux/macOS 的包装方式，Windows 自动降级），`wrap()` 把命令与参数包装为受沙箱约束的调用并说明降级原因。
