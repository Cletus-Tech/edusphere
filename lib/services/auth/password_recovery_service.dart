import 'package:supabase_flutter/supabase_flutter.dart';
class PasswordRecoveryService {
 final SupabaseClient _client=Supabase.instance.client;
 Future<Map<String,dynamic>> call(Map<String,dynamic> body) async {final r=await _client.functions.invoke('admin-password-resets',body:body);final d=Map<String,dynamic>.from(r.data as Map);if(r.status>=400||d['error']!=null)throw Exception(d['error']??'Recovery request failed.');return d;}
 Future<Map<String,dynamic>> request(String email,String message)=>call({'action':'request','email':email,'message':message});
 Future<Map<String,dynamic>> status(String id,String code)=>call({'action':'status','request_id':id,'request_code':code});
 Future<Map<String,dynamic>> submitInfo(String id,String code,String response)=>call({'action':'submit_info','request_id':id,'request_code':code,'response':response});
 Future<Map<String,dynamic>> setPassword(String id,String code,String password)=>call({'action':'set_password','request_id':id,'request_code':code,'password':password});
 Future<List<Map<String,dynamic>>> listRequests() async {final d=await call({'action':'admin_list'});return (d['requests'] as List? ?? []).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}
 Future<void> review(String id,String decision,{String message='',String questions=''}) async {await call({'action':'review','request_id':id,'decision':decision,'message':message,'questions':questions});}
}