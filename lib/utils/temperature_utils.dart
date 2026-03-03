class TemperatureUtils {
  static int cToF(int celsius) {
    return (celsius * 9 / 5).round() + 32;
  }

  static int fToC(int fahrenheit) {
    return ((fahrenheit - 32) * 5 / 9).round();
  }

  static int displayTemp(int celsius, bool isFahrenheit) {
    return isFahrenheit ? cToF(celsius) : celsius;
  }
}
