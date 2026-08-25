
import 'dart:io';

void main() {
  final file = File('e:/Student System/apps/android_app/lib/features/teacher/screens/teacher_courses_groups_screen.dart');
  var content = file.readAsStringSync();

  // Replace build method start to use Scaffold
  content = content.replaceFirst('    return Column(', '    return Scaffold(\n      backgroundColor: Colors.transparent,\n      floatingActionButton: FloatingActionButton.extended(\n        onPressed: () => _openCreateGroupDialog(),\n        icon: const Icon(Icons.group_add_rounded),\n        label: const Text(''?????? ?????''),\n        backgroundColor: AppColors.primary,\n        foregroundColor: Colors.white,\n      ),\n      body: Column(');
  
  // Now we need to remove the '?????? ?????' button from the search bar if it exists, or just close the Scaffold.
  // We find the end of the build method
  final endBuildIdx = content.lastIndexOf('    );');
  if (endBuildIdx != -1) {
    content = content.replaceRange(endBuildIdx, endBuildIdx + 6, '    ),\n  );');
  }
  
  file.writeAsStringSync(content);
}

