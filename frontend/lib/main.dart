import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

void main() {
  runApp(const RoboticSurgeryApp());
}

class RoboticSurgeryApp extends StatelessWidget {
  const RoboticSurgeryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Robotic Surgery AI Platform',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8F9FA),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          primary: const Color(0xFF0F766E),
          surface: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.grey.shade100,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFF0F766E), width: 1.5),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0F766E),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          color: Colors.white,
        ),
      ),
      home: const AuthScreen(),
    );
  }
}

// AUTHENTICATION SCREEN (LOGIN & REGISTER)

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLoginMode = true;
  bool isLoading = false;

  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController firstNameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();

  String selectedRole = 'patient';
  String errorMessage = '';

  final String baseUrl = 'http://127.0.0.1:8000';

  Future<void> submitAuth() async {
    if (usernameController.text.trim().isEmpty || passwordController.text.trim().isEmpty) {
      setState(() => errorMessage = 'Please enter username and password.');
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    final endpoint = isLoginMode ? '/login' : '/register';
    final url = Uri.parse('$baseUrl$endpoint');

    Map<String, dynamic> bodyData = {
      'username': usernameController.text.trim(),
      'password': passwordController.text.trim(),
    };

    if (!isLoginMode) {
      bodyData['role'] = selectedRole;
      bodyData['first_name'] = firstNameController.text.trim();
      bodyData['last_name'] = lastNameController.text.trim();
    }

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(bodyData),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        if (isLoginMode) {
          final String token = data['access_token'];
          final String role = data['role'];
          final String? pseudoId = data['pseudo_id'];
          final String username = data['username'] ?? '';

          if (!mounted) return;
          if (role == 'patient') {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => PatientDashboard(
                  token: token,
                  pseudoId: pseudoId ?? username,
                  username: username,
                  baseUrl: baseUrl,
                ),
              ),
            );
          } else if (role == 'surgeon') {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => SurgeonDashboard(
                  token: token,
                  username: username,
                  baseUrl: baseUrl,
                ),
              ),
            );
          }
        } else {
          setState(() {
            isLoginMode = true;
            errorMessage = 'Account created successfully. Please log in.';
          });
        }
      } else {
        setState(() {
          errorMessage = data['detail'] ?? 'Authentication failed.';
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Network error: Unable to connect to server.';
      });
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.monitor_heart_outlined,
                      size: 48,
                      color: Color(0xFF0F766E),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isLoginMode ? 'Sign In' : 'Create Account',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isLoginMode
                          ? 'Robotic Surgery AI Portal'
                          : 'Register as Patient or Surgeon',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 28),
                    TextField(
                      controller: usernameController,
                      decoration: const InputDecoration(
                        hintText: 'Username',
                        prefixIcon: Icon(Icons.person_outline, size: 20),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        hintText: 'Password',
                        prefixIcon: Icon(Icons.lock_outline, size: 20),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (!isLoginMode) ...[
                      TextField(
                        controller: firstNameController,
                        decoration: const InputDecoration(
                          hintText: 'First Name',
                          prefixIcon: Icon(Icons.badge_outlined, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: lastNameController,
                        decoration: const InputDecoration(
                          hintText: 'Last Name',
                          prefixIcon: Icon(Icons.badge_outlined, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: selectedRole,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.medical_information_outlined, size: 20),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'patient', child: Text('Patient')),
                          DropdownMenuItem(value: 'surgeon', child: Text('Surgeon / Doctor')),
                        ],
                        onChanged: (val) => setState(() => selectedRole = val!),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (errorMessage.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          errorMessage,
                          style: TextStyle(color: Colors.red.shade800, fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    ElevatedButton(
                      onPressed: isLoading ? null : submitAuth,
                      child: isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : Text(isLoginMode ? 'LOGIN' : 'REGISTER'),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          isLoginMode = !isLoginMode;
                          errorMessage = '';
                        });
                      },
                      child: Text(
                        isLoginMode
                            ? "Don't have an account? Register"
                            : 'Already registered? Log in',
                        style: const TextStyle(color: Color(0xFF0F766E), fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// PATIENT DASHBOARD

class PatientDashboard extends StatefulWidget {
  final String token;
  final String pseudoId;
  final String username;
  final String baseUrl;

  const PatientDashboard({
    super.key,
    required this.token,
    required this.pseudoId,
    required this.username,
    required this.baseUrl,
  });

  @override
  State<PatientDashboard> createState() => _PatientDashboardState();
}

class _PatientDashboardState extends State<PatientDashboard> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<dynamic> pendingExams = [];
  bool isLoadingExams = false;

  int selectedWeek = 1;
  double painLevel = 3;
  final TextEditingController feverController = TextEditingController(text: '36.6');
  bool shortnessOfBreath = false;
  bool isSubmitting = false;
  String logStatusMessage = '';
  bool hasAnomaly = false;

  String activePlanId = 'ACTIVE_PLAN';
  String activeSurgeryType = 'Surgery loading...';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    fetchPatientExams();
  }

  Future<void> fetchPatientExams() async {
    if (widget.pseudoId.isEmpty || widget.pseudoId == 'N/A') return;
    setState(() => isLoadingExams = true);
    final url = Uri.parse('${widget.baseUrl}/patient-exams/${widget.pseudoId}');

    try {
      final response = await http.get(
        url,
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      if (response.statusCode == 200) {
        setState(() {
          pendingExams = jsonDecode(response.body);
        });
      }
    } catch (_) {} finally {
      if (mounted) setState(() => isLoadingExams = false);
    }
  }

  Future<void> completeExamWithFile(int examId) async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'dcm'],
    );

    if (result != null && result.files.single.bytes != null) {
      PlatformFile file = result.files.single;

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${widget.baseUrl}/upload-exam'),
      );

      request.fields['exam_id'] = examId.toString();
      request.fields['uploaded_by'] = 'PATIENT';

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          file.bytes!,
          filename: file.name,
        ),
      );

      try {
        var streamedResponse = await request.send();
        var response = await http.Response.fromStream(streamedResponse);
        if (response.statusCode == 200) {
          fetchPatientExams();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('File ${file.name} successfully uploaded!'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Error while uploading the file.'), backgroundColor: Colors.red),
          );
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error connecting to server.'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> submitRecoveryLog() async {
    setState(() {
      isSubmitting = true;
      logStatusMessage = '';
    });

    final url = Uri.parse('${widget.baseUrl}/patient-recovery-log');
    final double? fever = double.tryParse(feverController.text.trim());

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'plan_id': activePlanId,
          'pseudo_id': widget.pseudoId,
          'week_number': selectedWeek,
          'pain_level': painLevel.toInt(),
          'fever_celsius': fever,
          'shortness_of_breath': shortnessOfBreath,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        setState(() {
          hasAnomaly = data['anomaly_detected'] ?? false;
          logStatusMessage = data['message'] ?? 'Recovery log recorded successfully.';
        });
      } else {
        setState(() {
          logStatusMessage = data['detail'] ?? 'Failed to submit recovery log.';
        });
      }
    } catch (e) {
      setState(() => logStatusMessage = 'Error connecting to server.');
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Patient Portal (${widget.username})'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF0F766E),
          labelColor: const Color(0xFF0F766E),
          tabs: const [
            Tab(icon: Icon(Icons.notifications_active_outlined), text: 'Pending Exams'),
            Tab(icon: Icon(Icons.favorite_outline), text: 'Recovery Log'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, size: 20),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const AuthScreen()),
              );
            },
          )
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  color: const Color(0xFFF1F5F9),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Row(
                      children: [
                        const Icon(Icons.shield_outlined, color: Color(0xFF0F766E), size: 32),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Privacy-Protected Patient Identity', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              const SizedBox(height: 2),
                              Text('Patient ID / UUID: ${widget.pseudoId}', style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Required Pre-Op Exams', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: fetchPatientExams,
                    )
                  ],
                ),
                const SizedBox(height: 12),
                if (isLoadingExams)
                  const Center(child: CircularProgressIndicator())
                else if (pendingExams.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: Center(child: Text('No pending exam requests from your surgeon.')),
                    ),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: pendingExams.length,
                    itemBuilder: (context, index) {
                      final exam = pendingExams[index];
                      final bool isCompleted = exam['status'] == 'COMPLETED';
                      final String? filePath = exam['file_path'];

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: Icon(
                            isCompleted ? Icons.check_circle : Icons.pending_actions,
                            color: isCompleted ? Colors.green : Colors.orange,
                          ),
                          title: Text(exam['exam_name'] ?? 'Exam'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Surgery: ${exam['surgery_type']} | Status: ${exam['status']}'),
                              if (filePath != null && filePath.isNotEmpty)
                                Text('File: ${filePath.split('/').last}', style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.w500)),
                            ],
                          ),
                          trailing: isCompleted
                              ? const Chip(
                                  label: Text('Uploaded'),
                                  backgroundColor: Colors.greenAccent,
                                  avatar: Icon(Icons.done, size: 16, color: Colors.black54),
                                )
                              : ElevatedButton.icon(
                                  onPressed: () => completeExamWithFile(int.parse(exam['id'].toString())),
                                  icon: const Icon(Icons.upload_file, size: 16),
                                  label: const Text('Upload File'),
                                  style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12)),
                                ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          // RECOVERY LOG TAB
          SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Weekly Post-Operative Recovery Check', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text('Log your symptoms for up to 4 weeks following your surgical procedure.', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.teal.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Assigned Procedure: $activeSurgeryType', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
                      const SizedBox(height: 2),
                      Text('Associated Plan ID: #$activePlanId', style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Select Recovery Week', style: TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 10),
                        SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(value: 1, label: Text('W1')),
                            ButtonSegment(value: 2, label: Text('W2')),
                            ButtonSegment(value: 3, label: Text('W3')),
                            ButtonSegment(value: 4, label: Text('W4')),
                          ],
                          selected: {selectedWeek},
                          onSelectionChanged: (set) => setState(() => selectedWeek = set.first),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Pain Level (1-10)', style: TextStyle(fontWeight: FontWeight.w600)),
                            Chip(
                              label: Text('${painLevel.toInt()}/10'),
                              backgroundColor: painLevel >= 7 ? Colors.red.shade100 : Colors.teal.shade50,
                              side: BorderSide.none,
                            ),
                          ],
                        ),
                        Slider(
                          value: painLevel,
                          min: 1,
                          max: 10,
                          divisions: 9,
                          activeColor: const Color(0xFF0F766E),
                          onChanged: (val) => setState(() => painLevel = val),
                        ),
                        const SizedBox(height: 16),
                        const Text('Body Temperature (°C)', style: TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        TextField(
                          controller: feverController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(hintText: 'e.g., 36.8', prefixIcon: Icon(Icons.thermostat_outlined, size: 20)),
                        ),
                        const SizedBox(height: 16),
                        CheckboxListTile(
                          title: const Text('Shortness of breath / Dyspnea'),
                          value: shortnessOfBreath,
                          activeColor: const Color(0xFF0F766E),
                          contentPadding: EdgeInsets.zero,
                          onChanged: (val) => setState(() => shortnessOfBreath = val!),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: isSubmitting ? null : submitRecoveryLog,
                            child: isSubmitting
                                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : const Text('SUBMIT RECOVERY LOG'),
                          ),
                        ),
                        if (logStatusMessage.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: hasAnomaly ? Colors.red.shade50 : Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: hasAnomaly ? Colors.red.shade200 : Colors.green.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(hasAnomaly ? Icons.warning_amber_rounded : Icons.check_circle_outline, color: hasAnomaly ? Colors.red.shade800 : Colors.green.shade800),
                                const SizedBox(width: 12),
                                Expanded(child: Text(logStatusMessage, style: TextStyle(color: hasAnomaly ? Colors.red.shade900 : Colors.green.shade900, fontSize: 13))),
                              ],
                            ),
                          ),
                        ]
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// SURGEON DASHBOARD

class SurgeonDashboard extends StatefulWidget {
  final String token;
  final String username;
  final String baseUrl;

  const SurgeonDashboard({
    super.key,
    required this.token,
    required this.username,
    required this.baseUrl,
  });

  @override
  State<SurgeonDashboard> createState() => _SurgeonDashboardState();
}

class _SurgeonDashboardState extends State<SurgeonDashboard> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final TextEditingController pseudoIdController = TextEditingController(text: '48e0b6ad-cf59-42d7-9c47-def020fb5bb7');
  final TextEditingController surgeryTypeController = TextEditingController(text: 'Robotic Mitral Valve Repair');
  final TextEditingController ageController = TextEditingController(text: '45');

  final TextEditingController paramKeyController = TextEditingController();
  final TextEditingController paramValueController = TextEditingController();
  Map<String, dynamic> clinicalParametersMap = {};

  List<dynamic> availableExamsList = [];
  List<dynamic> missingExamsList = [];
  bool actionRequired = false;
  bool isCheckingParams = false;
  List<dynamic> patientExamsStatus = [];

  final List<String> recentPatientIds = [];

  final TextEditingController planIdController = TextEditingController();
  final TextEditingController executedProcedureController = TextEditingController(text: 'Robotic Surgery');
  final TextEditingController complicationsController = TextEditingController();
  final TextEditingController surgeonCommentsController = TextEditingController();

  String selectedOutcome = 'EXCELLENT';
  bool isGenerating = false;
  bool isReplanning = false;
  Map<String, dynamic>? generatedPlanResult;
  String errorMessage = '';

  // local editable list of procedural steps + controller for real-time re-planning
  List<TextEditingController> stepControllers = [];
  final TextEditingController newStepController = TextEditingController();
  final TextEditingController modificationReasonController = TextEditingController(text: 'Modification in real time during surgery.');

  // Knowledge Base & RAG state
  List<dynamic> knowledgeDocs = [];
  bool isLoadingKB = false;
  bool isUploadingPaper = false;
  bool isAddingUrl = false;
  final TextEditingController paperTitleController = TextEditingController();
  final TextEditingController kbUrlTitleController = TextEditingController();
  final TextEditingController kbUrlController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    fetchKnowledgeBase();
  }

  void _setEditableSteps(List<dynamic> rawSteps) {
    for (final ctrl in stepControllers) {
      ctrl.dispose();
    }
    stepControllers = rawSteps
        .map((step) => TextEditingController(text: step.toString()))
        .toList();
  }

  List<String> _currentStepsList() {
    return stepControllers
        .map((ctrl) => ctrl.text.trim())
        .where((text) => text.isNotEmpty)
        .toList();
  }

  @override
  void dispose() {
    for (final ctrl in stepControllers) {
      ctrl.dispose();
    }
    _tabController.dispose();
    super.dispose();
  }

  Future<void> checkAndRequestParameters() async {
    final currentId = pseudoIdController.text.trim();
    if (currentId.isNotEmpty && !recentPatientIds.contains(currentId)) {
      setState(() {
        recentPatientIds.add(currentId);
      });
    }

    setState(() {
      isCheckingParams = true;
      errorMessage = '';
      availableExamsList.clear();
      missingExamsList.clear();
    });

    final url = Uri.parse('${widget.baseUrl}/required-parameters');

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'surgery_type': surgeryTypeController.text.trim(),
          'pseudo_id': currentId,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        setState(() {
          availableExamsList = data['available_parameters'] ?? [];
          missingExamsList = data['missing_parameters'] ?? [];
          actionRequired = data['action_required'] ?? false;
        });
        fetchPatientExamsForSurgeon();
      } else {
        setState(() {
          errorMessage = data['detail'] ?? 'Failed to check parameters.';
        });
      }
    } catch (e) {
      setState(() => errorMessage = 'Error connecting to server.');
    } finally {
      if (mounted) setState(() => isCheckingParams = false);
    }
  }

  Future<void> fetchPatientExamsForSurgeon() async {
    final url = Uri.parse('${widget.baseUrl}/patient-exams/${pseudoIdController.text.trim()}');
    try {
      final response = await http.get(url, headers: {'Authorization': 'Bearer ${widget.token}'});
      if (response.statusCode == 200) {
        setState(() => patientExamsStatus = jsonDecode(response.body));
      }
    } catch (_) {}
  }

  Future<void> surgeonUploadExamFile(int examId) async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'dcm'],
    );

    if (result != null && result.files.single.bytes != null) {
      PlatformFile file = result.files.single;

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${widget.baseUrl}/upload-exam'),
      );

      request.fields['exam_id'] = examId.toString();
      request.fields['uploaded_by'] = 'SURGEON';

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          file.bytes!,
          filename: file.name,
        ),
      );

      try {
        var streamedResponse = await request.send();
        var response = await http.Response.fromStream(streamedResponse);
        if (response.statusCode == 200) {
          fetchPatientExamsForSurgeon();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('File ${file.name} uploaded successfully!'), backgroundColor: Colors.green),
          );
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Error during file upload.'), backgroundColor: Colors.red),
          );
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error connecting to server.'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> generateSurgicalPlan() async {
    if (actionRequired) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Warning: Patient has missing parameters. Planning may require review.'), backgroundColor: Colors.orange),
      );
    }

    setState(() {
      isGenerating = true;
      errorMessage = '';
      generatedPlanResult = null;
      _setEditableSteps([]);
    });

    final url = Uri.parse('${widget.baseUrl}/generate-plan');

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'pseudo_id': pseudoIdController.text.trim(),
          'surgery_type': surgeryTypeController.text.trim(),
          'age': int.tryParse(ageController.text.trim()) ?? 45,
          'clinical_parameters': clinicalParametersMap,
        }),
      ).timeout(const Duration(seconds: 90));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        setState(() {
          generatedPlanResult = data;
          String planIdStr = data['plan_id']?.toString() ?? '';
          planIdController.text = planIdStr;

          if (data['plan'] != null && data['plan']['procedural_steps'] != null) {
            _setEditableSteps(List.from(data['plan']['procedural_steps']));
          }
        });
      } else {
        setState(() => errorMessage = data['detail'] ?? 'Failed to generate plan.');
      }
    } catch (e) {
      setState(() => errorMessage = e.toString().contains('TimeoutException')
          ? 'The image analysis is taking longer than expected. Please try again.'
          : 'Error connecting to server.');
    } finally {
      if (mounted) setState(() => isGenerating = false);
    }
  }

  // sends the updated procedural steps and the reason for modification to the backend for real-time re-planning.
  Future<void> updateAndReplanSurgery() async {
    if (planIdController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No active Plan ID found to update.')));
      return;
    }

    setState(() {
      isReplanning = true;
      errorMessage = '';
    });

    final url = Uri.parse('${widget.baseUrl}/update-and-replan');
    final updatedStepsInput = _currentStepsList();

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'plan_id': int.tryParse(planIdController.text.trim()) ?? 0,
          'modified_steps': updatedStepsInput,
          'modification_reason': modificationReasonController.text.trim(),
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        setState(() {
          if (generatedPlanResult != null) {
            generatedPlanResult!['plan'] = data['updated_plan'];
          }
          if (data['updated_plan'] != null && data['updated_plan']['procedural_steps'] != null) {
            _setEditableSteps(List.from(data['updated_plan']['procedural_steps']));
          }
        });
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Real-time re-planning completed successfully!'), backgroundColor: Colors.green),
        );
      } else {
        setState(() => errorMessage = data['detail'] ?? 'Failed to update and replan.');
      }
    } catch (e) {
      setState(() => errorMessage = 'Error connecting to server during re-planning.');
    } finally {
      if (mounted) setState(() => isReplanning = false);
    }
  }

  Future<void> fetchKnowledgeBase() async {
    setState(() => isLoadingKB = true);
    final url = Uri.parse('${widget.baseUrl}/knowledge-base');
    try {
      final response = await http.get(url, headers: {'Authorization': 'Bearer ${widget.token}'});
      if (response.statusCode == 200) {
        setState(() => knowledgeDocs = jsonDecode(response.body));
      }
    } catch (_) {} finally {
      if (mounted) setState(() => isLoadingKB = false);
    }
  }

  Future<void> uploadKnowledgePaper() async {
    if (paperTitleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a paper title first.'), backgroundColor: Colors.orange),
      );
      return;
    }

    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'txt', 'md'],
    );

    if (result != null && result.files.single.bytes != null) {
      setState(() => isUploadingPaper = true);
      PlatformFile file = result.files.single;

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${widget.baseUrl}/upload-knowledge-paper'),
      );
      request.headers['Authorization'] = 'Bearer ${widget.token}';
      request.fields['title'] = paperTitleController.text.trim();
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          file.bytes!,
          filename: file.name,
        ),
      );

      try {
        var streamed = await request.send();
        var response = await http.Response.fromStream(streamed);
        if (response.statusCode == 200) {
          paperTitleController.clear();
          fetchKnowledgeBase();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Paper "${file.name}" indexed in KB!'), backgroundColor: Colors.green),
          );
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to upload paper.'), backgroundColor: Colors.red),
          );
        }
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error connecting to server.'), backgroundColor: Colors.red),
        );
      } finally {
        if (mounted) setState(() => isUploadingPaper = false);
      }
    }
  }

  Future<void> addKnowledgeUrl() async {
    if (kbUrlTitleController.text.trim().isEmpty || kbUrlController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both title and URL.'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => isAddingUrl = true);
    final url = Uri.parse('${widget.baseUrl}/add-knowledge-url');

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'title': kbUrlTitleController.text.trim(),
          'url': kbUrlController.text.trim(),
        }),
      );

      if (response.statusCode == 200) {
        kbUrlTitleController.clear();
        kbUrlController.clear();
        fetchKnowledgeBase();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('URL added to Knowledge Base!'), backgroundColor: Colors.green),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to add URL.'), backgroundColor: Colors.red),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error connecting to server.'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => isAddingUrl = false);
    }
  }

  Future<void> submitPostOpFeedback() async {
    if (planIdController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter or generate a Plan ID first.')));
      return;
    }
    final url = Uri.parse('${widget.baseUrl}/surgeon-postop-feedback');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${widget.token}'},
        body: jsonEncode({
          'plan_id': planIdController.text.trim(),
          'pseudo_id': pseudoIdController.text.trim(),
          'procedure_executed': executedProcedureController.text.trim(),
          'complications': complicationsController.text.trim(),
          'outcome_rating': selectedOutcome,
          'surgeon_comments': surgeonCommentsController.text.trim(),
        }),
      );
      if (response.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Surgeon feedback saved successfully.')));
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to submit surgeon feedback.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Surgeon Portal (${widget.username})'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF0F766E),
          labelColor: const Color(0xFF0F766E),
          unselectedLabelColor: Colors.grey.shade600,
          tabs: const [
            Tab(icon: Icon(Icons.psychology_outlined, size: 20), text: 'AI Surgical Planner'),
            Tab(icon: Icon(Icons.menu_book_outlined, size: 20), text: 'Knowledge Base (RAG)'),
            Tab(icon: Icon(Icons.assignment_turned_in_outlined, size: 20), text: 'Post-Op Feedback'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, size: 20),
            onPressed: () {
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const AuthScreen()));
            },
          )
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: AI PLANNER + REAL-TIME RE-PLANNING
          SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Multi-Specialty Surgical Case Planning', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text('Select target procedure, query required parameters, verify patient exams, and generate a RAG-grounded AI surgical plan.', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: TextField(controller: pseudoIdController, decoration: const InputDecoration(labelText: 'Patient DB ID (UUID)'))),
                            const SizedBox(width: 16),
                            Expanded(child: TextField(controller: ageController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age (years)'))),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (recentPatientIds.isNotEmpty) ...[
                          const Text('Recent patients:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            children: recentPatientIds.map((id) {
                              return ActionChip(
                                label: Text(id.length > 8 ? '${id.substring(0, 8)}...' : id, style: const TextStyle(fontSize: 11)),
                                backgroundColor: Colors.teal.shade50,
                                onPressed: () {
                                  setState(() {
                                    pseudoIdController.text = id;
                                  });
                                  checkAndRequestParameters();
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 4),
                        TextField(
                          controller: surgeryTypeController,
                          decoration: const InputDecoration(labelText: 'Target Surgical Procedure', hintText: 'e.g., Robotic Mitral Valve Repair'),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: isCheckingParams ? null : checkAndRequestParameters,
                            icon: const Icon(Icons.manage_search_outlined),
                            label: isCheckingParams
                                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Text('CHECK & ASSIGN REQUIRED PARAMETERS'),
                          ),
                        ),
                        if (availableExamsList.isNotEmpty || missingExamsList.isNotEmpty || patientExamsStatus.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          const Text('Parameter Check Results:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          const SizedBox(height: 12),
                          if (availableExamsList.isNotEmpty) ...[
                            const Text('Available in External Database:', style: TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: availableExamsList.map((exam) {
                                return Chip(
                                  label: Text(exam.toString().toUpperCase(), style: const TextStyle(fontSize: 12, color: Colors.green)),
                                  backgroundColor: Colors.green.shade50,
                                  avatar: const Icon(Icons.check_circle, color: Colors.green, size: 16),
                                  side: BorderSide.none,
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (missingExamsList.isNotEmpty) ...[
                            const Text('Missing (Pending Exams for Patient):', style: TextStyle(fontSize: 12, color: Colors.deepOrange, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: missingExamsList.map((exam) {
                                return Chip(
                                  label: Text(exam.toString().toUpperCase(), style: const TextStyle(fontSize: 12, color: Colors.deepOrange)),
                                  backgroundColor: Colors.orange.shade50,
                                  avatar: const Icon(Icons.warning_amber_rounded, color: Colors.deepOrange, size: 16),
                                  side: BorderSide.none,
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (patientExamsStatus.isNotEmpty) ...[
                            const Text('Detailed Exam Status & Surgeon Upload:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(height: 8),
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: patientExamsStatus.length,
                              itemBuilder: (context, index) {
                                final examItem = patientExamsStatus[index];
                                final bool isDone = examItem['status'] == 'COMPLETED';
                                final String? filePath = examItem['file_path'];

                                return ListTile(
                                  dense: true,
                                  title: Text(examItem['exam_name'] ?? 'Esame'),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Status: ${examItem['status']} | By: ${examItem['uploaded_by'] ?? "N/D"}'),
                                      if (filePath != null && filePath.isNotEmpty)
                                        Text('File: ${filePath.split('/').last}', style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.w500)),
                                    ],
                                  ),
                                  trailing: isDone
                                      ? const Chip(
                                          label: Text('Uploaded successfully'),
                                          backgroundColor: Colors.greenAccent,
                                          avatar: Icon(Icons.done, size: 16, color: Colors.black54),
                                        )
                                      : ElevatedButton.icon(
                                          onPressed: () => surgeonUploadExamFile(int.parse(examItem['id'].toString())),
                                          icon: const Icon(Icons.upload, size: 14),
                                          label: const Text('Upload File'),
                                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
                                        ),
                                );
                              },
                            ),
                          ]
                        ],
                        const Divider(height: 32),
                        const Text('Additional Clinical Parameters (Manual):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: TextField(controller: paramKeyController, decoration: const InputDecoration(labelText: 'Parameter Name'))),
                            const SizedBox(width: 8),
                            Expanded(child: TextField(controller: paramValueController, decoration: const InputDecoration(labelText: 'Value'))),
                            IconButton(
                              icon: const Icon(Icons.add_circle, color: Color(0xFF0F766E)),
                              onPressed: () {
                                if (paramKeyController.text.isNotEmpty) {
                                  setState(() {
                                    clinicalParametersMap[paramKeyController.text.trim()] = paramValueController.text.trim();
                                    paramKeyController.clear();
                                    paramValueController.clear();
                                  });
                                }
                              },
                            )
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          children: clinicalParametersMap.entries.map((entry) {
                            return Chip(
                              label: Text('${entry.key}: ${entry.value}'),
                              onDeleted: () => setState(() => clinicalParametersMap.remove(entry.key)),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: isGenerating ? null : generateSurgicalPlan,
                            icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                            label: isGenerating
                                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : const Text('GENERATE SURGICAL PLAN'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: actionRequired ? Colors.orange.shade800 : const Color(0xFF0F766E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (errorMessage.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(errorMessage, style: TextStyle(color: Colors.red.shade900, fontWeight: FontWeight.bold)),
                  ),
                ],
                if (generatedPlanResult != null) ...[
                  const SizedBox(height: 24),
                  const Text('Generated Surgical Plan & Closed-Loop Validation', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Card(
                    color: const Color(0xFFF8FAFC),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: Colors.teal.shade100, borderRadius: BorderRadius.circular(6)),
                            child: Text('Plan ID Generated: #${planIdController.text}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Chip(
                                label: Text(
                                  generatedPlanResult!['plan']?['recommended_approach'] ?? 'UNDETERMINED',
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F766E)),
                                ),
                                backgroundColor: Colors.teal.shade50,
                                side: BorderSide.none,
                              ),
                              const Spacer(),
                              Chip(
                                label: Text(
                                  generatedPlanResult!['validation']?['is_valid'] == true ? 'CCS Approved' : 'Requires Review',
                                  style: TextStyle(color: generatedPlanResult!['validation']?['is_valid'] == true ? Colors.green.shade900 : Colors.orange.shade900),
                                ),
                                backgroundColor: generatedPlanResult!['validation']?['is_valid'] == true ? Colors.green.shade100 : Colors.orange.shade100,
                                side: BorderSide.none,
                              ),
                            ],
                          ),
                          const Divider(height: 24),
                          const Text('Risk Assessment:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 4),
                          Text(generatedPlanResult!['plan']?['risk_assessment'] ?? 'N/A', style: const TextStyle(fontSize: 13)),
                          const SizedBox(height: 16),

                          // This section allows the surgeon to modify procedural steps and request re-planning.
                          const Text('Real-Time Procedural Steps & Re-planning Editor:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F766E))),
                          const SizedBox(height: 4),
                          Text('Modify, reorder, or add steps below during surgery. The AI agent will automatically re-plan subsequent phases using RAG guidelines.', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                          const SizedBox(height: 10),
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: stepControllers.length,
                            itemBuilder: (context, index) {
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                elevation: 0,
                                color: Colors.white,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  child: Row(
                                    children: [
                                      Text('${index + 1}.', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextField(
                                          controller: stepControllers[index],
                                          decoration: const InputDecoration(isDense: true, border: InputBorder.none, filled: false),
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                      ),
                                      if (index > 0)
                                        IconButton(
                                          icon: const Icon(Icons.arrow_upward, size: 16),
                                          onPressed: () {
                                            setState(() {
                                              final item = stepControllers.removeAt(index);
                                              stepControllers.insert(index - 1, item);
                                            });
                                          },
                                        ),
                                      if (index < stepControllers.length - 1)
                                        IconButton(
                                          icon: const Icon(Icons.arrow_downward, size: 16),
                                          onPressed: () {
                                            setState(() {
                                              final item = stepControllers.removeAt(index);
                                              stepControllers.insert(index + 1, item);
                                            });
                                          },
                                        ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
                                        onPressed: () {
                                          setState(() {
                                            final removed = stepControllers.removeAt(index);
                                            removed.dispose();
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: newStepController,
                                  decoration: const InputDecoration(hintText: 'Add new procedural step...'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: () {
                                  if (newStepController.text.trim().isNotEmpty) {
                                    setState(() {
                                      stepControllers.add(TextEditingController(text: newStepController.text.trim()));
                                      newStepController.clear();
                                    });
                                  }
                                },
                                child: const Icon(Icons.add),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: modificationReasonController,
                            decoration: const InputDecoration(labelText: 'Reason for Modification / Clinical Context'),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: isReplanning ? null : updateAndReplanSurgery,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: isReplanning
                                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                  : const Text('SUBMIT MODIFICATIONS & RE-PLAN SUBSEQUENT PHASES'),
                              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ]
              ],
            ),
          ),

          // TAB 2: KNOWLEDGE BASE & RAG (PAPERS & URLS)
          SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Knowledge Base & Literature (RAG)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: fetchKnowledgeBase,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Upload scientific papers or add URLs so the AI planner and real-time re-planner reference clinical literature.', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Upload Research Paper / Guidelines (PDF, TXT, MD)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 10),
                        TextField(
                          controller: paperTitleController,
                          decoration: const InputDecoration(labelText: 'Paper or Guideline Title'),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: isUploadingPaper ? null : uploadKnowledgePaper,
                            icon: const Icon(Icons.upload_file, size: 18),
                            label: isUploadingPaper
                                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : const Text('SELECT FILE & UPLOAD TO KNOWLEDGE BASE'),
                          ),
                        ),
                        const Divider(height: 32),
                        const Text('Add Guideline or Research URL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 10),
                        TextField(
                          controller: kbUrlTitleController,
                          decoration: const InputDecoration(labelText: 'Source Title'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: kbUrlController,
                          decoration: const InputDecoration(labelText: 'URL (https://...)'),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: isAddingUrl ? null : addKnowledgeUrl,
                            icon: const Icon(Icons.link, size: 18),
                            label: isAddingUrl
                                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : const Text('ADD URL TO KNOWLEDGE BASE'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Indexed Knowledge Documents:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 12),
                if (isLoadingKB)
                  const Center(child: CircularProgressIndicator())
                else if (knowledgeDocs.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: Center(child: Text('No papers or URLs indexed yet.')),
                    ),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: knowledgeDocs.length,
                    itemBuilder: (context, index) {
                      final doc = knowledgeDocs[index];
                      final isUrl = doc['doc_type'] == 'url';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: Icon(
                            isUrl ? Icons.link : Icons.description_outlined,
                            color: const Color(0xFF0F766E),
                          ),
                          title: Text(doc['title'] ?? 'Document', style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text('Type: ${doc['doc_type'] ?? 'N/A'} | Source: ${doc['source_path'] ?? 'N/A'}'),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),

          // TAB 3: POST-OP FEEDBACK
          SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Post-Operative Surgeon Feedback', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text('Log actual procedure execution and deviations to improve future planning accuracy.', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(controller: planIdController, decoration: const InputDecoration(labelText: 'Plan ID')),
                        const SizedBox(height: 14),
                        TextField(controller: executedProcedureController, decoration: const InputDecoration(labelText: 'Executed Procedure')),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          value: selectedOutcome,
                          decoration: const InputDecoration(labelText: 'Outcome Rating'),
                          items: const [
                            DropdownMenuItem(value: 'EXCELLENT', child: Text('EXCELLENT')),
                            DropdownMenuItem(value: 'GOOD', child: Text('GOOD')),
                            DropdownMenuItem(value: 'COMPLICATED', child: Text('COMPLICATED')),
                          ],
                          onChanged: (val) => setState(() => selectedOutcome = val!),
                        ),
                        const SizedBox(height: 14),
                        TextField(controller: complicationsController, decoration: const InputDecoration(labelText: 'Complications (Optional)')),
                        const SizedBox(height: 14),
                        TextField(controller: surgeonCommentsController, maxLines: 3, decoration: const InputDecoration(labelText: 'Surgeon Comments / Deviations')),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(onPressed: submitPostOpFeedback, child: const Text('SUBMIT FEEDBACK')),
                        )
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}