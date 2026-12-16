import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/campus_event_model.dart';

class CampusEventService {
  static const String collectionName = 'campus_events';

  final FirebaseFirestore _firestore;

  CampusEventService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(collectionName);

  /// Real-time stream of campus events ordered newest first, with optional limit.
  Stream<List<CampusEventModel>> streamEvents({int? limit}) {
    Query<Map<String, dynamic>> query =
        _collection.orderBy('createdAt', descending: true);
    if (limit != null && limit > 0) {
      query = query.limit(limit);
    }
    return query.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => CampusEventModel.fromFirestore(doc))
          .toList();
    });
  }

  /// Create a new campus event document.
  Future<String> createEvent(CampusEventModel event) async {
    final docRef = _collection.doc();
    final now = DateTime.now();
    final toSave = event.copyWith(
      id: docRef.id,
      createdAt: now,
      updatedAt: now,
    );
    await docRef.set(toSave.toMap());
    return docRef.id;
  }

  /// Update an existing campus event document.
  Future<void> updateEvent(CampusEventModel event) async {
    final toSave = event.copyWith(updatedAt: DateTime.now());
    await _collection.doc(event.id).update(toSave.toMap());
  }

  /// Delete a campus event document.
  Future<void> deleteEvent(String eventId) async {
    await _collection.doc(eventId).delete();
  }
}
