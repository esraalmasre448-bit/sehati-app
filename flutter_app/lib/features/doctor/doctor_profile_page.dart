import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/api/api_client.dart';
import 'doctor_branches_page.dart';
import 'doctor_workdays.dart';
import '../security/app_lock.dart';
import 'doctor_workplaces_page.dart';
import '../security/account_deletion_section.dart';
import '../../core/notifications/unifiedpush_settings_card.dart';

class DoctorProfilePage extends StatefulWidget {
 const DoctorProfilePage({super.key, required this.onAccountDeleted});
 final Future<void> Function() onAccountDeleted;
 @override State<DoctorProfilePage> createState()=>_DoctorProfilePageState();
}
class _DoctorProfilePageState extends State<DoctorProfilePage>{
 final api=ApiClient();
 final imagePicker=ImagePicker();
 String photo='';
 final name=TextEditingController(),bio=TextEditingController(),license=TextEditingController(),city=TextEditingController(),address=TextEditingController(),clinic=TextEditingController(),hospital=TextEditingController(),hospitalHours=TextEditingController(),fee=TextEditingController(),years=TextEditingController(),emergencyPhone=TextEditingController();
 List<Map<String,dynamic>> specialties=[];String? specialtyId;Set<int> days={1,2,3,4,5,6,7};int start=9,end=17,slot=30,capacity=30;bool loading=true,saving=false,emergencyAvailable=false,isAvailable=false,approved=false,subscriptionActive=false;String message='';
 @override void initState(){super.initState();_load();}
 @override void dispose(){for(final c in [name,bio,license,city,address,clinic,hospital,hospitalHours,fee,years,emergencyPhone]){c.dispose();}api.close();super.dispose();}
 Future<void> _load()async{try{final results=await Future.wait([api.get('/api/v1/doctor/profile'),api.get('/api/v1/specialties')]);final p=results[0]['profile'] as Map<String,dynamic>?;final raw=results[1]['items'];specialties=raw is List?raw.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():[];if(p!=null){photo=(p['photo']??'').toString();name.text=(p['name']??'').toString();bio.text=(p['bio']??'').toString();license.text=(p['licenseNumber']??'').toString();city.text=(p['city']??'').toString();address.text=(p['address']??'').toString();clinic.text=(p['clinicName']??'').toString();hospital.text=(p['hospitalName']??'').toString();hospitalHours.text=(p['hospitalHours']??'').toString();emergencyPhone.text=(p['emergencyPhone']??'').toString();emergencyAvailable=p['emergencyAvailable']==true;isAvailable=p['isAvailable']==true;approved=p['approved']==true;subscriptionActive=p['subscriptionActive']==true;fee.text=(p['consultationFee']??'').toString();years.text=(p['yearsExperience']??'').toString();specialtyId=p['specialtyId']?.toString();start=(p['startHour'] as num?)?.toInt()??9;end=(p['endHour'] as num?)?.toInt()??17;slot=(p['slotMinutes'] as num?)?.toInt()??30;capacity=(p['dailyCapacity'] as num?)?.toInt()??30;days=normalizeDoctorWorkDays(p['workDays']);}}on ApiException catch(e){message=e.message;}catch(_){message='تعذر تحميل بيانات الملف.';}finally{if(mounted)setState(()=>loading=false);}}
 Future<void> _save()async{if(name.text.trim().isEmpty){setState(()=>message='الاسم الكامل مطلوب.');return;}setState((){saving=true;message='';});try{await api.put('/api/v1/doctor/profile',body:{'name':name.text.trim(),'specialtyId':specialtyId,'photo':photo,'bio':bio.text.trim(),'licenseNumber':license.text.trim(),'yearsExperience':int.tryParse(years.text),'city':city.text.trim(),'address':address.text.trim(),'clinicName':clinic.text.trim(),'hospitalName':hospital.text.trim(),'hospitalHours':hospitalHours.text.trim(),'consultationFee':double.tryParse(fee.text),'startHour':start,'endHour':end,'slotMinutes':slot,'dailyCapacity':capacity,'workDays':days.toList(),'isAvailable':isAvailable,'emergencyAvailable':emergencyAvailable,'emergencyPhone':emergencyPhone.text.trim()});if(mounted)setState(()=>message='تم حفظ الملف. يبقى الحساب بانتظار مراجعة الإدارة إذا لم يكن معتمداً.');}on ApiException catch(e){if(mounted)setState(()=>message=e.message);}catch(_){if(mounted)setState(()=>message='تعذر حفظ الملف.');}finally{if(mounted)setState(()=>saving=false);}}
 Future<void> _pickPhoto()async{
  try{
   final picked=await imagePicker.pickImage(source:ImageSource.gallery,maxWidth:256,maxHeight:256,imageQuality:70);
   if(picked==null)return;
   final bytes=await picked.readAsBytes();
   if(bytes.isEmpty||bytes.length>90000){if(mounted)setState(()=>message='الصورة كبيرة أو غير مدعومة. اختر صورة أصغر.');return;}
   if(mounted)setState(()=>photo=base64Encode(bytes));
  }catch(_){if(mounted)setState(()=>message='تعذر اختيار الصورة.');}
 }
 Widget _doctorAvatar(){
  if(photo.isNotEmpty){
   try{return ClipOval(child:Image.memory(base64Decode(photo),width:104,height:104,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const CircleAvatar(radius:52,child:Icon(Icons.person,size:42))));}
   catch(_){}
  }
  return const CircleAvatar(radius:52,child:Icon(Icons.person,size:42));
 }
 Widget _field(TextEditingController c,String label,{int lines=1,TextInputType? type})=>Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:c,maxLines:lines,keyboardType:type,decoration:InputDecoration(labelText:label)));
 @override Widget build(BuildContext context){if(loading)return const Scaffold(body:Center(child:CircularProgressIndicator()));return Scaffold(appBar:AppBar(title:const Text('ملف الطبيب'),actions:[IconButton(tooltip:'موقع العمل',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DoctorWorkplacesPage())),icon:const Icon(Icons.my_location)),IconButton(tooltip:'فروع العيادة',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DoctorBranchesPage())),icon:const Icon(Icons.location_city_outlined))]),body:ListView(padding:const EdgeInsets.all(16),children:[
  const Text('أكمل بياناتك المهنية ومواعيد العيادة لإرسالها للمراجعة.',style:TextStyle(height:1.5)),
  Center(child:Column(children:[
   _doctorAvatar(),
   const SizedBox(height:8),
   OutlinedButton.icon(onPressed:saving?null:_pickPhoto,icon:const Icon(Icons.photo_camera_back_outlined),label:Text(photo.isEmpty?'إضافة صورة شخصية':'تغيير الصورة')),
   if(photo.isNotEmpty)TextButton.icon(onPressed:saving?null:()=>setState(()=>photo=''),icon:const Icon(Icons.delete_outline),label:const Text('حذف الصورة')),
  ])),
  const AppLockSettingsSection(),
  const UnifiedPushSettingsCard(),
  AccountDeletionSection(onDeleted: widget.onAccountDeleted),
  Card(child: ListTile(leading: const Icon(Icons.my_location), title: const Text('مواقع العمل'), subtitle: const Text('إعداد موقع العيادة والمشفى وصلاحيات الموقع'), trailing: const Icon(Icons.chevron_left), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DoctorWorkplacesPage())))),const SizedBox(height:14),
  _field(name,'الاسم الكامل'),
  DropdownButtonFormField<String>(value:specialties.any((s)=>s['id'].toString()==specialtyId)?specialtyId:null,decoration:const InputDecoration(labelText:'التخصص'),items:specialties.map((s)=>DropdownMenuItem(value:s['id'].toString(),child:Text((s['name']??'').toString()))).toList(),onChanged:(v)=>setState(()=>specialtyId=v)),
  const SizedBox(height:10),_field(license,'رقم الترخيص'),_field(years,'سنوات الخبرة',type:TextInputType.number),_field(city,'المدينة'),_field(clinic,'اسم العيادة'),_field(address,'عنوان العيادة',lines:2),_field(bio,'نبذة مهنية',lines:4),const Divider(),const Text('العمل في المشفى (اختياري)',style:TextStyle(fontWeight:FontWeight.bold)),_field(hospital,'اسم المشفى'),_field(hospitalHours,'أيام وساعات الدوام بالمشفى'),_field(fee,'أجرة المعاينة',type:TextInputType.number),
  const Divider(),
  SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('استقبال حجوزات المرضى'),subtitle:Text(!approved?'يتطلب اعتماد الحساب من الإدارة.':!subscriptionActive?'يتطلب اشتراكاً فعالاً.':'تظهر العيادة للمرضى عند تفعيل الاستقبال.'),value:isAvailable,onChanged:saving?null:(v)=>setState(()=>isAvailable=v&&(approved&&subscriptionActive))),
  const Text('استقبال حالات الطوارئ',style:TextStyle(fontWeight:FontWeight.bold)),
  SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('إظهار العيادة ضمن أطباء الطوارئ'),subtitle:const Text('لن يظهر حسابك في قائمة الطوارئ إلا إذا كان معتمداً واشتراكه فعالاً.'),value:emergencyAvailable,onChanged:saving?null:(v)=>setState(()=>emergencyAvailable=v)),
  _field(emergencyPhone,'رقم الاتصال للطوارئ',type:TextInputType.phone),
  const SizedBox(height:8),
  const Text('أيام العمل'),Wrap(spacing:4,children:[for(final d in doctorWorkDayOrder)FilterChip(label:Text(doctorWorkDayNames[d]!),selected:days.contains(d),onSelected:(v)=>setState(()=>v?days.add(d):days.remove(d)))]),
  const SizedBox(height:10),_number('بداية الدوام',start,0,23,(v)=>setState(()=>start=v)),_number('نهاية الدوام',end,1,24,(v)=>setState(()=>end=v)),_number('مدة الموعد بالدقائق',slot,10,180,(v)=>setState(()=>slot=v)),_number('الحد الأقصى للحجوزات يومياً',capacity,1,500,(v)=>setState(()=>capacity=v)),
  if(message.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Text(message)),
  FilledButton(onPressed:saving?null:_save,child:Text(saving?'جارٍ الحفظ...':'حفظ وإرسال للمراجعة'))
 ]));}
 Widget _number(String label,int value,int min,int max,ValueChanged<int> onChanged)=>Padding(padding:const EdgeInsets.only(top:10),child:Row(children:[Expanded(child:Text(label)),IconButton(onPressed:value>min?()=>onChanged(value-1):null,icon:const Icon(Icons.remove_circle_outline)),Text('$value'),IconButton(onPressed:value<max?()=>onChanged(value+1):null,icon:const Icon(Icons.add_circle_outline))]));
}
