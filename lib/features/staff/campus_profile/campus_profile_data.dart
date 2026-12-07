import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

/// One campus the person may open on the Campus profile page.
class ProfileCampus {
  const ProfileCampus(this.key, this.label);
  final String key;
  final String label;
}

/// One of the three certificate images (logo, signature, stamp).
class BrandImage {
  const BrandImage(this.field, this.label, this.url);
  final String field;
  final String label;
  final String? url;
}

class CampusProfile {
  const CampusProfile({
    required this.kind,
    this.name = '',
    this.code,
    this.address,
    this.pincode,
    this.email,
    this.phone,
    this.website,
    this.cityName,
    this.state,
    this.city,
    this.udise,
    this.affiliation,
    this.boards = const [],
    this.aishe,
    this.university,
    this.universityLocked = false,
    this.brands = const [],
  });

  factory CampusProfile.fromJson(Map<String, dynamic> j) => CampusProfile(
    kind: asStr(j['kind']) ?? 'school',
    name: asStr(j['name']) ?? '',
    code: asStr(j['code']),
    address: asStr(j['address']),
    pincode: asStr(j['pincode']),
    email: asStr(j['email']),
    phone: asStr(j['phone']),
    website: asStr(j['website']),
    cityName: asStr(j['city_name']),
    state: asStr(j['state']),
    city: asStr(j['city']),
    udise: asStr(j['udise_code']),
    affiliation: asStr(j['affiliation_no']),
    boards: [for (final b in (j['boards'] as List? ?? const [])) '$b'],
    aishe: asStr(j['aishe_code']),
    university: asStr(j['university_name']),
    universityLocked: asBool(j['university_locked']),
    brands: [
      for (final b in asMapList(j['brands']))
        BrandImage(
          asStr(b['field']) ?? '',
          asStr(b['label']) ?? '',
          asStr(b['url']),
        ),
    ],
  );

  /// school | college
  final String kind;
  final String name;
  final String? code;
  final String? address;
  final String? pincode;
  final String? email;
  final String? phone;
  final String? website;
  final String? cityName;
  final String? state;
  final String? city;
  final String? udise;
  final String? affiliation;
  final List<String> boards;
  final String? aishe;
  final String? university;
  final bool universityLocked;
  final List<BrandImage> brands;

  bool get isSchool => kind == 'school';
}

/// What the page opens with: the campuses to choose from, the chosen one's
/// profile (null when none), and whether it can be edited.
class CampusProfilePage {
  const CampusProfilePage({
    this.options = const [],
    this.selected = '',
    this.canEdit = false,
    this.profile,
  });

  factory CampusProfilePage.fromJson(Map<String, dynamic> j) =>
      CampusProfilePage(
        options: [
          for (final o in asMapList(j['options']))
            ProfileCampus(asStr(o['key']) ?? '', asStr(o['label']) ?? ''),
        ],
        selected: asStr(j['selected']) ?? '',
        canEdit: asBool(asMap(j['can'])['edit']),
        profile: j['profile'] == null
            ? null
            : CampusProfile.fromJson(asMap(j['profile'])),
      );

  final List<ProfileCampus> options;
  final String selected;
  final bool canEdit;
  final CampusProfile? profile;
}

class CampusProfileRepository {
  CampusProfileRepository(this._api);
  final ApiClient _api;

  Future<CampusProfilePage> page(String campus) async =>
      CampusProfilePage.fromJson(
        (await _api.get(
          '/console/campus-profile',
          query: {if (campus.isNotEmpty) 'campus': campus},
        )).data,
      );

  /// Saves the text fields and any new images; [remove] names the images to
  /// delete (logo / signature / stamp). Returns the server's message.
  Future<({String message, CampusProfile? profile})> save({
    required String campus,
    required Map<String, String> fields,
    Map<String, String> images = const {},
    Set<String> remove = const {},
  }) async {
    final r = await _api.upload(
      '/console/campus-profile',
      fields: {
        'campus': campus,
        ...fields,
        for (final f in remove) 'remove_$f': '1',
      },
      files: images,
    );
    final p = asMap(asMap(r.data)['profile']);
    return (
      message: r.message,
      profile: p.isEmpty ? null : CampusProfile.fromJson(p),
    );
  }
}

final campusProfileRepoProvider = Provider<CampusProfileRepository>(
  (ref) => CampusProfileRepository(ref.watch(apiProvider)),
);

final campusProfileProvider = FutureProvider.autoDispose
    .family<CampusProfilePage, String>(
      (ref, campus) => ref.watch(campusProfileRepoProvider).page(campus),
      retry: (_, _) => null,
    );
