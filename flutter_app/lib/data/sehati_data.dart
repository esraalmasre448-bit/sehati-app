import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
class SehatiData {
 static final auth=FirebaseAuth.instance, db=FirebaseFirestore.instance;
 static String get uid=>auth.currentUser?.uid??'';
 static Stream<List<Map<String,dynamic>>> doctors({String query='',String specialty=''})=>db.collection('doctors').where('approved',isEqualTo:true).snapshots().map((s)=>s.docs.map((d)=>{'uid':d.id,...d.data()}).where((d){final q=query.toLowerCase();return (q.isEmpty||['name','city','specialty'].any((k)=>(d[k]??'').toString().toLowerCase().contains(q)))&&(specialty.isEmpty||d['specialty']==specialty);}).toList());
 static Stream<Map<String,dynamic>?> health()=>db.collection('healthProfiles').doc(uid).snapshots().map((d)=>d.data());
 static Future<void> saveHealth(Map<String,dynamic> v)=>db.collection('healthProfiles').doc(uid).set({...v,'uid':uid,'updatedAt':FieldValue.serverTimestamp()});
 static Stream<List<Map<String,dynamic>>> patientAppointments()=>db.collection('appointments').where('patientId',isEqualTo:uid).snapshots().map((s)=>s.docs.map((d)=>{'id':d.id,...d.data()}).toList());
 static Stream<List<Map<String,dynamic>>> prescriptions()=>db.collection('prescriptions').where('patientId',isEqualTo:uid).snapshots().map((s)=>s.docs.map((d)=>{'id':d.id,...d.data()}).toList());
 static Stream<List<Map<String,dynamic>>> medications()=>db.collection('medicationReminders').doc(uid).collection('items').snapshots().map((s)=>s.docs.map((d)=>{'id':d.id,...d.data()}).toList());
 static Stream<List<Map<String,dynamic>>> conversations()=>db.collection('conversations').where('participants',arrayContains:uid).snapshots().map((s)=>s.docs.map((d)=>{'id':d.id,...d.data()}).toList());
}