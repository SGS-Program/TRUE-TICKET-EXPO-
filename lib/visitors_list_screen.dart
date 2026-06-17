import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart' as launcher;

class VisitotsListScreen extends StatefulWidget {
  const VisitotsListScreen({super.key});

  @override
  State<VisitotsListScreen> createState() => _VisitotsListScreenState();
}

class _VisitotsListScreenState extends State<VisitotsListScreen> {
  bool _isLoading = true;
  String? _error;
  List<dynamic> _allVisitors = [];
  List<dynamic> _todayVisitors = [];
  List<dynamic> _yesterdayVisitors = [];

  @override
  void initState() {
    super.initState();
    _fetchVisitors();
  }

  Future<void> _fetchVisitors() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final double lt = prefs.getDouble('lt') ?? 145.0;
      final double ln = prefs.getDouble('ln') ?? 145.0;
      final String deviceId = prefs.getString('device_id') ?? '1234';
      final int cid = prefs.getInt('cid') ?? 21472147;

      final Map<String, String> requestBody = {
        'cid': cid.toString(),
        'ln': ln.toString(),
        'lt': lt.toString(),
        'device_id': deviceId,
        'type': '1103',
      };

      debugPrint('--- FETCH VISITORS REQUEST ---');
      debugPrint('URL: https://truetickets.in/ai/api/m_api/');
      debugPrint('Body: $requestBody');

      final response = await http.post(
        Uri.parse('https://truetickets.in/ai/api/m_api/'),
        body: requestBody,
      );

      debugPrint('--- FETCH VISITORS RESPONSE ---');
      debugPrint('Status: ${response.statusCode}');
      debugPrint('Body: ${response.body}');

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['status'] == 'success') {
          setState(() {
            _allVisitors = data['all']?['data'] ?? [];
            _todayVisitors = data['today']?['data'] ?? [];
            _yesterdayVisitors = data['yesterday']?['data'] ?? [];
            _isLoading = false;
          });
        } else {
          setState(() {
            _error = data['message'] ?? 'Failed to fetch data';
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _error = 'Server returned status code: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Fetch Visitors Error: $e');
      if (mounted) {
        setState(() {
          _error = 'Error fetching visitors: $e';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Use MediaQuery for responsive padding
    final mediaQuery = MediaQuery.of(context);
    final isTablet = mediaQuery.size.width > 600;
    final horizontalPadding = isTablet ? 30.0 : 20.0;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF2D3748)),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            'Visitors',
            style: TextStyle(
              color: Color(0xFF2D3748),
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: Color(0xFF2D3748)),
              onPressed: _fetchVisitors,
            ),
          ],
          bottom: const TabBar(
            indicatorColor: Color(0xFF0D47A1),
            labelColor: Color(0xFF0D47A1),
            labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            unselectedLabelColor: Colors.grey,
            tabs: [
              Tab(text: 'All'),
              Tab(text: 'Today'),
              Tab(text: 'Yesterday'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF0D47A1),
                ),
              )
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.error_outline_rounded, size: 60, color: Colors.red.shade400),
                          const SizedBox(height: 16),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              color: Color(0xFF2D3748),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: _fetchVisitors,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Try Again'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0D47A1),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          )
                        ],
                      ),
                    ),
                  )
                : Padding(
                    padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                    child: TabBarView(
                      children: [
                        _buildVisitorList(_allVisitors),
                        _buildVisitorList(_todayVisitors),
                        _buildVisitorList(_yesterdayVisitors),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildVisitorList(List<dynamic> visitors) {
    if (visitors.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline_rounded, size: 80, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              'No visitors registered yet.',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: visitors.length,
      padding: const EdgeInsets.only(top: 15, bottom: 24),
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        final visitor = visitors[index] as Map<String, dynamic>;
        final String name = visitor['name'] ?? 'Unknown';
        final String company = visitor['company_name'] ?? '';
        final String mobile = visitor['mobile'] ?? '';
        final String dtime = visitor['dtime'] ?? '';
        final int members = int.tryParse(visitor['members']?.toString() ?? '1') ?? 1;

        // Extract initials for avatar
        final initials = name.trim().split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join().toUpperCase();

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8),
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _showVisitorDetails(visitor),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: const Color(0xFFE3F2FD),
                    child: Text(
                      initials.isNotEmpty ? initials : 'V',
                      style: const TextStyle(
                        color: Color(0xFF0D47A1),
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0B2545),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (members > 1)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8F5E9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '+$members',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        if (company.isNotEmpty)
                          Text(
                            company,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(Icons.phone_outlined, size: 14, color: Colors.grey.shade400),
                            const SizedBox(width: 4),
                            Text(
                              mobile,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade500,
                              ),
                            ),
                            const Spacer(),
                            Icon(Icons.access_time_rounded, size: 14, color: Colors.grey.shade400),
                            const SizedBox(width: 4),
                            Text(
                              dtime.length > 16 ? dtime.substring(11, 16) : dtime,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showVisitorDetails(Map<String, dynamic> visitor) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final String name = visitor['name'] ?? 'N/A';
        final String company = visitor['company_name'] ?? 'N/A';
        final String mobile = visitor['mobile'] ?? 'N/A';
        final String email = visitor['email'] ?? 'N/A';
        final String city = visitor['city'] ?? 'N/A';
        final String members = visitor['members']?.toString() ?? '1';
        final String referBy = visitor['refered_by'] ?? 'N/A';
        final String date = visitor['date'] ?? 'N/A';
        final String time = visitor['dtime'] ?? 'N/A';
        final String ticketId = visitor['id']?.toString() ?? 'N/A';

        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(28),
              topRight: Radius.circular(28),
            ),
          ),
          padding: const EdgeInsets.only(top: 8, bottom: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Pull Handler bar
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              // Header Card
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: const Color(0xFF0D47A1),
                      child: const Icon(Icons.person_rounded, color: Colors.white, size: 36),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0B2545),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ticket ID: #$ticketId',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Divider(color: Color(0xFFE2E8F0), height: 1),
              
              // Details list
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                  child: Column(
                    children: [
                      _buildDetailRow(Icons.business_rounded, 'Company Name', company),
                      _buildDetailRow(Icons.phone_iphone_rounded, 'Mobile Number', mobile, isPhone: true),
                      _buildDetailRow(Icons.email_outlined, 'Email Address', email),
                      _buildDetailRow(Icons.location_city_rounded, 'City', city),
                      _buildDetailRow(Icons.group_outlined, 'Total Members', members),
                      _buildDetailRow(Icons.connect_without_contact_rounded, 'Referred By', referBy),
                      _buildDetailRow(Icons.calendar_today_rounded, 'Registration Date', '$date (${time.length > 16 ? time.substring(11, 16) : time})'),
                    ],
                  ),
                ),
              ),
              const Divider(color: Color(0xFFE2E8F0), height: 1),
              const SizedBox(height: 16),
              // Call action button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          final uri = Uri.parse('tel:$mobile');
                          launcher.launchUrl(uri);
                        },
                        icon: const Icon(Icons.phone_rounded, color: Colors.white),
                        label: const Text('Call Visitor'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D47A1),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      child: const Text(
                        'Close',
                        style: TextStyle(color: Color(0xFF2D3748), fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, {bool isPhone = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: const Color(0xFF475569), size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade500,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? 'N/A' : value,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF1E293B),
                    fontWeight: FontWeight.w500,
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
