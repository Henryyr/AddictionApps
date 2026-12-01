enum AlertType {
  urlBlock,
  antiSmoke,
  shalatNow,
  phoneLock;

  static AlertType fromName(String name) => AlertType.values.firstWhere(
        (e) => e.name == name,
        orElse: () => AlertType.urlBlock,
      );
}
