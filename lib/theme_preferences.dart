enum AppearanceMode {
  system('跟随系统'),
  light('浅色'),
  dark('深色');

  const AppearanceMode(this.label);
  final String label;
}

enum ThemeAccent {
  jade('松石绿'),
  sky('晴空蓝'),
  rose('玫瑰红'),
  iris('鸢尾紫'),
  gold('琥珀金');

  const ThemeAccent(this.label);
  final String label;
}
