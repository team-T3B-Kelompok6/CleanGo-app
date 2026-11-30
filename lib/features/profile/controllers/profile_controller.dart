import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../data/customer_profile_service.dart';
import '../models/user_profile_model.dart';

class ProfileController extends ChangeNotifier {
  ProfileController({
    TokenStorage? tokenStorage,
    CustomerProfileService? service,
  }) : _tokenStorage = tokenStorage,
       _service = service ?? CustomerProfileService() {
    _profile = _initialProfile;
  }

  final TokenStorage? _tokenStorage;
  final CustomerProfileService _service;
  String? _error;
  bool _loading = false;
  int _profileRequest = 0;
  String? get error => _error;
  bool get loading => _loading;

  Future<void> loadFromApi() async {
    final token = await _tokenStorage?.readAccessToken();
    if (token == null || token.isEmpty) {
      _loading = false;
      notifyListeners();
      return;
    }
    final request = ++_profileRequest;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final profile = await _service.fetchProfile(token);
      if (request == _profileRequest) _profile = profile;
    } catch (_) {
      if (request == _profileRequest)
        _error = 'Profil belum dapat dimuat. Coba lagi.';
    } finally {
      if (request == _profileRequest) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> updateProfileRemote({
    String? fullName,
    String? email,
    String? phoneNumber,
    String? gender,
    DateTime? birthDate,
  }) async {
    final token = await _tokenStorage?.readAccessToken();
    if (token == null || token.isEmpty) {
      updateProfile(
        fullName: fullName,
        email: email,
        phoneNumber: phoneNumber,
        gender: gender,
        birthDate: birthDate,
      );
      return true;
    }
    try {
      _profile = await _service.updateProfile(
        token,
        fullName: fullName,
        email: email,
        phoneNumber: phoneNumber,
        gender: gender,
        birthDate: birthDate,
      );
      notifyListeners();
      return true;
    } catch (e) {
      _error = e is ApiException
          ? e.message
          : 'Gagal menyimpan data ke server.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> uploadProfilePhotoRemote({
    required List<int> bytes,
    required String contentType,
  }) async {
    final token = await _tokenStorage?.readAccessToken();
    if (token == null || token.isEmpty) {
      _error = 'Sesi tidak ditemukan. Silakan masuk kembali.';
      notifyListeners();
      return false;
    }
    try {
      _profile = await _service.uploadPhoto(
        token,
        bytes: bytes,
        contentType: contentType,
      );
      _error = null;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> changePasswordRemote({
    required String currentPassword,
    required String newPassword,
  }) async {
    final token = await _tokenStorage?.readAccessToken();
    if (token == null || token.isEmpty) {
      // Never pretend the password changed: without a session the server would
      // keep the old password and the user would think it was updated.
      _error = 'Sesi tidak ditemukan. Silakan masuk kembali.';
      notifyListeners();
      return false;
    }
    try {
      await _service.changePassword(
        token,
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _error = null;
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  static final UserProfileModel _initialProfile = UserProfileModel(
    id: '',
    customerId: '',
    fullName: '',
    phoneNumber: '',
    isPhoneVerified: true,
    email: '',
    gender: null,
    birthDate: null,
    avatarAsset: '',
  );

  late UserProfileModel _profile;

  UserProfileModel get profile => _profile;

  String get id => _profile.id;
  String get customerId => _profile.customerId;
  String get fullName => _profile.fullName;
  String get phoneNumber => _profile.phoneNumber;
  bool get isPhoneVerified => _profile.isPhoneVerified;
  String get email => _profile.email;
  String? get gender => _profile.gender;
  DateTime? get birthDate => _profile.birthDate;
  String get formattedBirthDate => _profile.formattedBirthDate;
  String get avatarAsset => _profile.avatarAsset;
  String? get avatarUrl => _profile.avatarUrl;
  String get avatarSource => _profile.avatarSource;

  void resetProfile() {
    _profileRequest++;
    _profile = _initialProfile;
    _loading = false;
    _error = null;
    notifyListeners();
  }

  void restoreSignedInProfile({
    required int id,
    required String name,
    required String email,
    String? phone,
  }) {
    _profileRequest++;
    _profile = UserProfileModel.fromCustomerJson({
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
    });
    notifyListeners();
  }

  void updateProfile({
    String? fullName,
    String? phoneNumber,
    bool? isPhoneVerified,
    String? email,
    String? gender,
    DateTime? birthDate,
    String? avatarAsset,
  }) {
    _profile = _profile.copyWith(
      fullName: fullName,
      phoneNumber: phoneNumber,
      isPhoneVerified: isPhoneVerified,
      email: email,
      gender: gender,
      birthDate: birthDate,
      avatarAsset: avatarAsset,
    );
    notifyListeners();
  }

  void updateAvatar(String asset) {
    if (_profile.avatarAsset != asset) {
      _profile = _profile.copyWith(avatarAsset: asset);
      notifyListeners();
    }
  }

  void updateAvatarUrl(String url) {
    if (_profile.avatarUrl != url) {
      _profile = _profile.copyWith(avatarUrl: url);
      notifyListeners();
    }
  }

  void setPhoneVerified(bool verified) {
    if (_profile.isPhoneVerified != verified) {
      _profile = _profile.copyWith(isPhoneVerified: verified);
      notifyListeners();
    }
  }
}
