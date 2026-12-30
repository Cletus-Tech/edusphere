import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import 'academic_structure/academic_structure_screen.dart';
import 'academic_structure/academic_programme_manager_screen.dart';
import 'academic_structure/academic_faculty_department_manager_screen.dart';
import 'academic_structure/academic_admission_criteria_manager_screen.dart';
import 'academic_structure/bulk_normalized_academic_import_screen.dart';
import 'app_settings/admin_app_settings_screen.dart';
import 'audit_log/audit_log_screen.dart';
import 'cbt/cbt_control_center_screen.dart';
import 'notifications/admin_notifications_screen.dart';
import 'creator_profile/creator_profile_management_screen.dart';
import 'exam_prep/subject_manager_screen.dart';
import 'learning_materials/admin_learning_materials_screen.dart';
import 'education_news/education_news_sources_screen.dart';
import 'education_news/education_news_review_screen.dart';
import 'education_news/university_source_coverage_screen.dart';
import 'moderation/moderation_screen.dart';
import 'support/support_inbox_screen.dart';
import 'users/admin_users_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
 const AdminDashboardScreen({super.key});
 @override State<AdminDashboardScreen> createState()=>_AdminDashboardScreenState();
}
class _AdminDashboardScreenState extends State<AdminDashboardScreen>{
 final _search=TextEditingController();
 @override void dispose(){_search.dispose();super.dispose();}
 void _open(Widget page)=>Navigator.push(context,MaterialPageRoute(builder:(_)=>page));
 List<_AdminTool> get tools=>[
 _AdminTool('University catalogue','Institutions and bulk catalogue imports',Icons.account_balance_rounded,()=>_open(const AcademicStructureScreen()),['university','institution','import']),
 _AdminTool('Programmes','Faculties, departments and courses',Icons.school_rounded,()=>_open(const AcademicProgrammeManagerScreen()),['faculty','department','course']),
 _AdminTool('Faculties & departments','Maintain the academic structure',Icons.account_tree_rounded,()=>_open(const AcademicFacultyDepartmentManagerScreen()),['academic']),
 _AdminTool('Admission requirements','Cut-offs, screening and entry criteria',Icons.fact_check_rounded,()=>_open(const AcademicAdmissionCriteriaManagerScreen()),['jamb','utme','admission']),
 _AdminTool('Bulk academic import','Import structured academic records',Icons.cloud_upload_rounded,()=>_open(const BulkNormalizedAcademicImportScreen()),['upload','csv','json']),
 _AdminTool('Learning materials','Create and organise lessons and resources',Icons.folder_copy_rounded,()=>_open(const AdminLearningMaterialsScreen()),['lessons','content']),
 _AdminTool('CBT control centre','Exams, questions, attempts and settings',Icons.quiz_rounded,()=>_open(const CbtControlCenterScreen()),['exam','question','test']),
 _AdminTool('JAMB subjects','Manage JAMB subject list',Icons.assignment_rounded,()=>_open(const SubjectManagerScreen(categoryId:'jamb',categoryLabel:'JAMB')),['subject']),
 _AdminTool('WAEC subjects','Manage WAEC subject list',Icons.menu_book_rounded,()=>_open(const SubjectManagerScreen(categoryId:'waec',categoryLabel:'WAEC')),['subject']),
 _AdminTool('NECO subjects','Manage NECO subject list',Icons.edit_document,()=>_open(const SubjectManagerScreen(categoryId:'neco',categoryLabel:'NECO')),['subject']),
 _AdminTool('News sources','Manage trusted publishers and sources',Icons.newspaper_rounded,()=>_open(const EducationNewsSourcesScreen()),['education news']),
 _AdminTool('News review','Verify, publish or reject submitted news',Icons.fact_check_outlined,()=>_open(const EducationNewsReviewScreen()),['education news']),
 _AdminTool('University information coverage','Track official and alternative sources',Icons.hub_rounded,()=>_open(const UniversitySourceCoverageScreen()),['website','university']),
 _AdminTool('Moderation & reports','Review flagged posts and comments',Icons.flag_rounded,()=>_open(const ModerationScreen()),['community','flagged']),
 _AdminTool('Users & roles','Manage accounts and access permissions',Icons.manage_accounts_rounded,()=>_open(const AdminUsersScreen()),['accounts','permissions']),
 _AdminTool('Notifications','Send announcements and platform updates',Icons.notifications_active_outlined,()=>_open(const AdminNotificationsScreen()),['messages','announcements']),
 _AdminTool('Support inbox','Review feedback and support requests',Icons.support_agent_rounded,()=>_open(const SupportInboxScreen()),['help','feedback']),
 _AdminTool('Creator profile','Manage bio, skills and portfolio',Icons.badge_rounded,()=>_open(const CreatorProfileManagementScreen()),['owner','about','projects']),
 _AdminTool('App settings','Branding, banners, features and uploads',Icons.settings_rounded,()=>_open(const AdminAppSettingsScreen()),['configuration','branding']),
 _AdminTool('Audit log','Review admin activity and change history',Icons.receipt_long_rounded,()=>_open(const AuditLogScreen()),['history','activity']),
 ];
 @override Widget build(BuildContext context){
 final q=_search.text.trim().toLowerCase(); final all=tools;
 final groups=<String,List<_AdminTool>>{'Academic data':all.take(5).toList(),'Learning & examinations':all.skip(5).take(5).toList(),'News & community':all.skip(10).take(4).toList(),'People & operations':all.skip(14).take(5).toList(),'Platform settings':all.skip(19).take(2).toList()};
 final filtered=groups.map((k,v)=>MapEntry(k,v.where((t)=>q.isEmpty||t.title.toLowerCase().contains(q)||t.description.toLowerCase().contains(q)||t.keywords.any((w)=>w.contains(q))).toList()));
 final count=filtered.values.fold<int>(0,(n,list)=>n+list.length);
 return Scaffold(appBar:AppBar(title:const Text('Admin workspace')),body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:900),child:ListView(padding:const EdgeInsets.fromLTRB(16,18,16,28),children:[
 Text('Manage Lenora',style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w700)),
 const SizedBox(height:4),Text('Choose an area to manage. Your tools are grouped by task.',style:Theme.of(context).textTheme.bodyMedium?.copyWith(color:AppColors.textSecondary)),
 const SizedBox(height:18),
 TextField(controller:_search,onChanged:(_)=>setState((){}),textInputAction:TextInputAction.search,decoration:InputDecoration(hintText:'Search admin tools',prefixIcon:const Icon(Icons.search_rounded),suffixIcon:q.isEmpty?null:IconButton(tooltip:'Clear search',onPressed:(){_search.clear();setState((){});},icon:const Icon(Icons.close_rounded)),filled:true,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none))),
 const SizedBox(height:10),Text('$count tools available',style:Theme.of(context).textTheme.labelMedium?.copyWith(color:AppColors.textSecondary)),
 for(final group in filtered.entries)if(group.value.isNotEmpty)...[
 Padding(padding:const EdgeInsets.only(top:18,bottom:8),child:Text(group.key,style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w700))),
 Card(margin:EdgeInsets.zero,clipBehavior:Clip.antiAlias,child:Column(children:[for(var i=0;i<group.value.length;i++)...[_AdminToolTile(tool:group.value[i]),if(i!=group.value.length-1)const Divider(height:1,indent:58)]]))
 ],
 if(count==0)Padding(padding:const EdgeInsets.symmetric(vertical:48),child:Column(children:[const Icon(Icons.search_off_rounded,size:42),const SizedBox(height:10),const Text('No matching admin tools'),TextButton(onPressed:(){_search.clear();setState((){});},child:const Text('Clear search'))]))
 ])))));
 }
}
class _AdminTool{final String title,description;final IconData icon;final VoidCallback onTap;final List<String> keywords;const _AdminTool(this.title,this.description,this.icon,this.onTap,this.keywords);}
class _AdminToolTile extends StatelessWidget{final _AdminTool tool;const _AdminToolTile({required this.tool});@override Widget build(BuildContext context){final accent=AppColors.accentGreen;return ListTile(onTap:tool.onTap,contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:5),leading:Container(width:40,height:40,decoration:BoxDecoration(color:accent.withOpacity(.12),borderRadius:BorderRadius.circular(12)),child:Icon(tool.icon,color:accent,size:21)),title:Text(tool.title,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w600)),subtitle:Text(tool.description,maxLines:2,overflow:TextOverflow.ellipsis),trailing:const Icon(Icons.chevron_right_rounded));}}
