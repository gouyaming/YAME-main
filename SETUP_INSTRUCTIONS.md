# FastVLM 项目设置说明

## 已完成的步骤

✅ 模型文件已下载到 `app/FastVLM/model/` 目录，包含 `fastvithd.mlpackage`  
✅ 代码已修改为使用通用的 `MLModel` API，不再依赖自动生成的 `fastvithd` 类

## 代码修改说明

我已经修改了 `app/FastVLM/FastVLM.swift` 文件，将代码从使用自动生成的 `fastvithd` 类改为使用通用的 `MLModel` API。这样可以避免需要 Xcode 自动生成 CoreML 类的问题。

主要修改：
- `VisionModelCoreML` 类现在使用 `MLModel?` 而不是 `fastvithd?`
- 模型从 bundle 中动态加载，支持在 `model` 子目录或根目录中查找
- 使用通用的 CoreML 预测 API

**注意**：虽然 Xcode 已经能够识别并生成 `fastvithd` 类（编译日志显示 CoreML 编译器正在运行），但当前代码使用通用 API 更加灵活，不依赖于自动生成的类。

如果你想使用自动生成的类型安全类，可以恢复原始代码并使用 `fastvithd()` 构造函数。

## 下一步：在 Xcode 中添加模型文件

虽然代码已经修改为动态加载模型，但为了确保模型文件被包含在应用 bundle 中，你仍然需要：

### 方法 1：通过 Xcode 添加（推荐）

1. 在 Xcode 中，找到左侧项目导航器中的 `FastVLM` 文件夹
2. 右键点击 `FastVLM` 文件夹，选择 "Add Files to 'YAME'..."
3. 导航到 `app/FastVLM/model/` 目录
4. 选择 `fastvithd.mlpackage` 文件
5. **重要**：确保勾选以下选项：
   - ✅ "Copy items if needed" (如果需要)
   - ✅ "Add to targets: FastVLM" (必须勾选 FastVLM target)
6. 点击 "Add" 按钮

### 方法 2：验证文件系统同步（如果使用方法 1 不可行）

由于项目使用了文件系统同步功能，`model` 文件夹中的文件应该自动被包含。如果文件没有出现在 Xcode 中：

1. 在 Xcode 中，选择项目文件
2. 在右侧检查器中，确保 "File System Synchronization" 已启用
3. 尝试清理并重新编译项目

## 模型文件位置

模型文件已下载到：
```
app/FastVLM/model/fastvithd.mlpackage
```

这个文件包含：
- CoreML 视觉编码器模型
- 用于生成 `fastvithd` Swift 类的元数据

## 验证编译成功

编译成功后，你应该能够：
1. 看到 `fastvithd` 类型可以被识别
2. 项目能够成功编译
3. 应用可以在模拟器或设备上运行
