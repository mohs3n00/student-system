
import 'dart:io';

void main() {
  final file = File('e:/Student System/apps/android_app/lib/features/teacher/screens/teacher_students_screen.dart');
  var content = file.readAsStringSync();

  // Replace build method start to use Scaffold
  content = content.replaceFirst('    return Column(', '    return Scaffold(\n      backgroundColor: Colors.transparent,\n      body: Column(');
  
  // Also add a FAB
  content = content.replaceFirst('        // 3. Students List', '        // 3. Students List');
  
  // But wait, there is a FAB needed? The user complained '?? ???? ????? ??? ???? ??????' (I can't find buttons to add students).
  // The '???? ????' button is in the search row. But if it's cut off, it's missing. A FAB is better.
  
  file.writeAsStringSync(content);
}

