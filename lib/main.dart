import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

const String kAgoraAppId = 'c20071893e06484689e25361631c1696';
const String kRazorpayTestKey = 'rzp_test_UDUuUU0asBMOhZ';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const HumsafarXApp());
}

class HumsafarXApp extends StatelessWidget {
  const HumsafarXApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HumsafarX',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.pink, useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _msgController = TextEditingController();
  late final Razorpay _razorpay;
  RtcEngine? _engine;
  bool _inCall = false;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError);
  }

  void _onPaymentSuccess(PaymentSuccessResponse res) {
    _showSnack('टेस्ट पेमेंट सफल: ${res.paymentId}');
  }

  void _onPaymentError(PaymentFailureResponse res) {
    _showSnack('पेमेंट रुका: ${res.message ?? "error"}');
  }

  void _showSnack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _sendMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    await FirebaseFirestore.instance.collection('messages').add({
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _msgController.clear();
  }

  Future<void> _toggleCall() async {
    if (_inCall) {
      await _engine?.leaveChannel();
      await _engine?.release();
      _engine = null;
      setState(() => _inCall = false);
      return;
    }
    await Permission.microphone.request();
    final engine = createAgoraRtcEngine();
    await engine.initialize(const RtcEngineContext(appId: kAgoraAppId));
    await engine.enableAudio();
    await engine.joinChannel(
      token: '',
      channelId: 'humsafarx_room',
      uid: 0,
      options: const ChannelMediaOptions(
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ),
    );
    _engine = engine;
    setState(() => _inCall = true);
  }

  void _startTestPayment() {
    _razorpay.open({
      'key': kRazorpayTestKey,
      'amount': 100, // ₹1.00 test
      'name': 'HumsafarX',
      'description': 'Test Subscription',
      'currency': 'INR',
    });
  }

  @override
  void dispose() {
    _razorpay.clear();
    _engine?.release();
    _msgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('HumsafarX'),
        actions: [
          IconButton(
            onPressed: _toggleCall,
            icon: Icon(_inCall ? Icons.call_end : Icons.call),
          ),
          TextButton(
            onPressed: _startTestPayment,
            child: const Text('Test Pay'),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('messages')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snap) {
                final docs = snap.data?.docs ?? [];
                return ListView.builder(
                  reverse: true,
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final data = docs[i].data() as Map<String, dynamic>;
                    return ListTile(title: Text('${data['text'] ?? ''}'));
                  },
                );
              },
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: TextField(
                    controller: _msgController,
                    decoration: const InputDecoration(hintText: 'मैसेज लिखें...'),
                  ),
                ),
              ),
              IconButton(onPressed: _sendMessage, icon: const Icon(Icons.send)),
            ],
          ),
        ],
      ),
    );
  }
}
