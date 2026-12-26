class BusinessSettings {
  const BusinessSettings({
    this.restaurantName = 'Shawarma Craver',
    this.address = '',
    this.phone = '',
    this.gstin = '',
    this.inactivityHours = 12,
  });

  final String restaurantName;
  final String address;
  final String phone;
  final String gstin;

  /// Hours without order activity after which an open shift is reported as
  /// a previous shift on the next launch.
  final int inactivityHours;

  Duration get inactivityThreshold => Duration(hours: inactivityHours);

  BusinessSettings copyWith({
    String? restaurantName,
    String? address,
    String? phone,
    String? gstin,
    int? inactivityHours,
  }) {
    return BusinessSettings(
      restaurantName: restaurantName ?? this.restaurantName,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      gstin: gstin ?? this.gstin,
      inactivityHours: inactivityHours ?? this.inactivityHours,
    );
  }

  Map<String, dynamic> toJson() => {
    'restaurantName': restaurantName,
    'address': address,
    'phone': phone,
    'gstin': gstin,
    'inactivityHours': inactivityHours,
  };

  factory BusinessSettings.fromJson(Map<String, dynamic> json) {
    const defaults = BusinessSettings();
    return BusinessSettings(
      restaurantName:
          (json['restaurantName'] as String?)?.trim().isNotEmpty == true
          ? (json['restaurantName'] as String).trim()
          : defaults.restaurantName,
      address: json['address'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      gstin: json['gstin'] as String? ?? '',
      inactivityHours: (json['inactivityHours'] as num?)?.toInt() ?? 12,
    );
  }
}

abstract interface class SettingsRepository {
  Stream<BusinessSettings> watchSettings();

  Future<void> updateSettings(BusinessSettings settings);
}
