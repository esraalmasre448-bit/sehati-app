import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api/api_client.dart';

class MedicalFilesPage extends StatefulWidget {const MedicalFilesPage({super.key});@override State<MedicalFilesPage> createState()=>_MedicalFilesPageState();}
class _MedicalFilesPageState extends State<MedicalFilesPage>{
 final imagePicker=ImagePicker();
 Future<_MedicalUpload?> _pickMedicalUpload() async {
  final source=await showModalBottomSheet<String>(context:context,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
   ListTile(leading:const Icon(Icons.camera_alt_outlined),title:const Text('التقاط صورة بالكاميرا'),onTap:()=>Navigator.pop(ctx,'camera')),
   ListTile(leading:const Icon(Icons.folder_open),title:const Text('اختيار صورة أو مستند'),onTap:()=>Navigator.pop(ctx,'file')),
  ])));
  if(source==null)return null;
  if(source=='camera'){
   final image=await imagePicker.pickImage(source:ImageSource.camera,imageQuality:90,maxWidth:2400,maxHeight:2400);
   if(image==null)return null;
   final bytes=await image.readAsBytes();
   return _MedicalUpload(image.name,(image.name.split('.').last).toLowerCase(),bytes);
  }
  final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:const['pdf','jpg','jpeg','png','webp','dcm'],withData:true);
  if(result==null||result.files.isEmpty)return null;
  final file=result.files.single,bytes=file.bytes;
  if(bytes==null||bytes.isEmpty)throw const FormatException('تعذر قراءة الملف من الجهاز.');
  return _MedicalUpload(file.name,(file.extension??'').toLowerCase(),bytes);
 }
 final api=ApiClient();late Future<List<Map<String,dynamic>>> future;bool uploading=false;String message='';
 @override void initState(){super.initState();future=_load();}
 @override void dispose(){api.close();super.dispose();}
 Future<List<Map<String,dynamic>>> _load()async{final r=await api.get('/api/v1/medical-files');final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
 void reload()=>setState(()=>future=_load());
 String _mime(String ext)=>switch(ext){'pdf'=>'application/pdf','jpg'||'jpeg'=>'image/jpeg','png'=>'image/png','webp'=>'image/webp','dcm'=>'application/dicom',_=>'application/octet-stream'};
 Future<void> upload()async{
  if(uploading)return;
  try{
   String? familyMemberId;
   final familyResponse=await api.get('/api/v1/family-members');
   final familyItems=familyResponse['items'] is List?(familyResponse['items'] as List).whereType<Map>().toList():<Map>[];
   if(familyItems.isNotEmpty){
    final selected=await showDialog<String?>(context:context,builder:(ctx)=>AlertDialog(title:const Text('لمن هذا الملف؟'),content:SizedBox(width:340,child:ListView(shrinkWrap:true,children:[ListTile(title:const Text('ملفي الشخصي'),onTap:()=>Navigator.pop(ctx,'')),...familyItems.map((m)=>ListTile(title:Text((m['fullName']??m['name']??'فرد العائلة').toString()),onTap:()=>Navigator.pop(ctx,m['id'].toString())))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إلغاء'))]));
    if(selected==null)return;familyMemberId=selected.isEmpty?null:selected;
   }
   final file=await _pickMedicalUpload();
   if(file==null)return;
   final bytes=file.bytes,ext=file.extension;
   if(bytes.length>20*1024*1024){setState(()=>message='الحد الأقصى لحجم الملف 20 ميغابايت.');return;}
   setState((){uploading=true;message='جارٍ تجهيز الرفع الآمن...';});
   final mime=_mime(ext);
   final signed=await api.post('/api/v1/medical-files/presign',body:{'fileName':file.name,'mimeType':mime,'sizeBytes':bytes.length,'category':'medical',if(familyMemberId!=null)'familyMemberId':familyMemberId});
   await api.putBytes(signed['uploadUrl'].toString(),bytes,mime);
   await api.post('/api/v1/medical-files/${signed['uploadId']}/complete');
   if(mounted){setState(()=>message='تم رفع الملف وحفظه بأمان.');reload();}
  }on ApiException catch(e){if(mounted)setState(()=>message=e.message);}
  catch(_){if(mounted)setState(()=>message='تعذر رفع الملف.');}
  finally{if(mounted)setState(()=>uploading=false);}
 }
 Future<void> openFile(String id)async{try{final r=await api.get('/api/v1/medical-files/$id/download');final uri=Uri.parse(r['url'].toString());if(!await launchUrl(uri,mode:LaunchMode.externalApplication)&&mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر فتح الملف.')));}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر فتح الملف.')));}}
 Future<void> _shareFile(String fileId, {String? familyMemberId}) async {
  try {
    final eligible = await api.get('/api/v1/medical-files/eligible-doctors',query:{if(familyMemberId!=null)'familyMemberId':familyMemberId});
    final current = await api.get('/api/v1/medical-files/$fileId/shares');
    final doctors = eligible['items'] is List
        ? (eligible['items'] as List).whereType<Map>().toList()
        : <Map>[];
    final shares = current['items'] is List
        ? (current['items'] as List).whereType<Map>().toList()
        : <Map>[];
    if (!mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مشاركة الملف الطبي'),
        content: SizedBox(
          width: 360,
          child: ListView(shrinkWrap: true, children: [
            const Text('الأطباء الذين لديك معهم موعد مؤكد أو مكتمل:'),
            if (doctors.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('لا يوجد طبيب مؤهل للمشاركة حالياً.'),
              ),
            ...doctors.map((d) {
              final doctorId = (d['doctorId'] ?? '').toString();
              final name = (d['name'] ?? 'طبيب').toString();
              final already = shares.any(
                (s) => (s['doctorId'] ?? '').toString() == doctorId,
              );
              return ListTile(
                title: Text(name),
                subtitle: Text((d['specialty'] ?? '').toString()),
                trailing: already
                    ? const Icon(Icons.check_circle)
                    : TextButton(
                        onPressed: () => Navigator.pop(ctx, doctorId),
                        child: const Text('مشاركة'),
                      ),
              );
            }),
            if (shares.isNotEmpty) const Divider(),
            if (shares.isNotEmpty) const Text('المشاركات الحالية'),
            ...shares.map((s) {
              final doctorId = (s['doctorId'] ?? '').toString();
              return ListTile(
                title: Text((s['doctorName'] ?? 'طبيب').toString()),
                subtitle: Text('تنتهي: ${s['expiresAt'] ?? ''}'),
                trailing: IconButton(
                  tooltip: 'إلغاء المشاركة',
                  icon: const Icon(Icons.link_off),
                  onPressed: () => Navigator.pop(ctx, 'revoke:$doctorId'),
                ),
              );
            }),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
    if (choice == null || choice.isEmpty) return;
    if (choice.startsWith('revoke:')) {
      final doctorId = choice.substring(7);
      await api.delete('/api/v1/medical-files/$fileId/share/$doctorId');
      if (mounted) setState(() => message = 'تم إلغاء مشاركة الملف.');
    } else {
      await api.post('/api/v1/medical-files/$fileId/share/$choice');
      if (mounted) setState(() => message = 'تمت مشاركة الملف لمدة 30 يوماً.');
    }
  } on ApiException catch (e) {
    if (mounted) setState(() => message = e.message);
  } catch (_) {
    if (mounted) setState(() => message = 'تعذر إدارة مشاركة الملف.');
  }
 }
 Future<void> replaceFile(Map<String,dynamic> oldFile)async{
  if(uploading)return;
  try{
   final replacement=await _pickMedicalUpload();
   if(replacement==null)return;
   if(replacement.bytes.isEmpty)throw const FormatException('تعذر قراءة الملف من الجهاز.');
   if(replacement.bytes.length>20*1024*1024)throw const FormatException('الحد الأقصى لحجم الملف 20 ميغابايت.');
   setState(()=>uploading=true);
   final familyId=oldFile['familyMemberId']?.toString();
   final mime=_mime(replacement.extension);
   final signed=await api.post('/api/v1/medical-files/presign',body:{'fileName':replacement.name,'mimeType':mime,'sizeBytes':replacement.bytes.length,'category':'medical',if(familyId!=null)'familyMemberId':familyId});
   await api.putBytes(signed['uploadUrl'].toString(),replacement.bytes,mime);
   await api.post('/api/v1/medical-files/${signed['uploadId']}/complete');
   // The replacement is committed. Deleting the old file is a separate API
   // operation, so report a partial outcome accurately if that cleanup fails.
   var oldFileDeleted=true;
   try {
    await api.delete('/api/v1/medical-files/${oldFile['id']}');
   } catch (_) {
    oldFileDeleted=false;
   }
   if(mounted){
    setState(()=>message=oldFileDeleted
      ?'تم استبدال الملف بنجاح.'
      :'تم حفظ الملف البديل، لكن تعذر حذف النسخة القديمة. يمكنك حذفها لاحقاً.');
    reload();
   }
  }on ApiException catch(e){if(mounted)setState(()=>message=e.message);}
  on FormatException catch(e){if(mounted)setState(()=>message=e.message.toString());}
  catch(_){if(mounted)setState(()=>message='تعذر استبدال الملف.');}
  finally{if(mounted)setState(()=>uploading=false);}
 }
 Future<void> deleteFile(String id)async{final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('حذف الملف؟'),content:const Text('سيتم حذف الملف الطبي من التخزين.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حذف'))]));if(yes!=true)return;try{await api.delete('/api/v1/medical-files/$id');reload();}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('ملفاتي الطبية'),actions:[IconButton(onPressed:reload,icon:const Icon(Icons.refresh))]),floatingActionButton:FloatingActionButton.extended(onPressed:uploading?null:upload,icon:uploading?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.upload_file),label:Text(uploading?'جارٍ الرفع':'رفع ملف')),body:Column(children:[
  const Padding(padding:EdgeInsets.all(14),child:Text('ارفع التقارير والوصفات والتحاليل بصيغة PDF أو صورة. الملفات خاصة ولا يمكن للطبيب الوصول إليها إلا بعد مشاركتها معه صراحةً، مع وجود موعد مؤهل.',style:TextStyle(height:1.5))),
  if(message.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(message)),
  Expanded(child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){if(s.hasError)return const Center(child:Text('تعذر تحميل الملفات.'));if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Center(child:Text('لا توجد ملفات طبية محفوظة.'));return ListView(children:s.data!.map((f){final id=(f['id']??'').toString(),size=((f['sizeBytes'] as num?)?.toInt()??0)/1024/1024;return ListTile(leading:const CircleAvatar(child:Icon(Icons.description_outlined)),title:Text((f['fileName']??'ملف طبي').toString()),subtitle:Text('${size.toStringAsFixed(1)} MB • ${f['category']??''}${(f['familyMemberName']??'').toString().isNotEmpty?' • ${f['familyMemberName']}':''}'),onTap:()=>openFile(id),trailing:Wrap(children:[IconButton(tooltip:'استبدال الملف',icon:const Icon(Icons.swap_horiz),onPressed:uploading?null:()=>replaceFile(f)),IconButton(tooltip:'مشاركة مع طبيب',icon:const Icon(Icons.share_outlined),onPressed:()=>_shareFile(id,familyMemberId:f['familyMemberId']?.toString())),IconButton(tooltip:'حذف',icon:const Icon(Icons.delete_outline),onPressed:()=>deleteFile(id))]));}).toList());}))
 ]));
}

class _MedicalUpload { const _MedicalUpload(this.name,this.extension,this.bytes); final String name; final String extension; final Uint8List bytes; }
