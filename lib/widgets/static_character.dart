import 'package:flutter/material.dart';

/// 角色状态：仅用于挑选合适的静态图，不再播放帧动画。
enum CharacterState { idle, bubble, pleading, happy, waiting, sleepy }

extension CharacterStateX on CharacterState {
  String get asset => 'assets/sprites/pose_${name}_0.png';
}

/// 全 App 统一的小鲸鱼静态立绘：无呼吸、无位移、无逐帧动画。
class StaticCharacter extends StatelessWidget {
  final CharacterState state;
  final double size;
  /// 指定高清立绘时优先使用它（如登录页、播放页）。
  final String? assetPath;
  final VoidCallback? onTap;

  const StaticCharacter({
    super.key,
    this.state = CharacterState.idle,
    this.size = 128,
    this.assetPath,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      assetPath ?? state.asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );
    if (onTap == null) return image;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: image,
    );
  }
}
