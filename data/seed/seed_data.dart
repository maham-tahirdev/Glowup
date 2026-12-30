/// Deterministic, realistic Lahore salon dataset for Phase 2B seeding.
/// Every generated document carries `seedBatch: seedBatchId`.
abstract final class SeedData {
  static const String seedBatchId = 'v1';

  static const List<String> salonImageUrls = [
    'https://res.cloudinary.com/mrhsawpr/image/upload/v1797560728/salon_1.jpg',
    'https://res.cloudinary.com/mrhsawpr/image/upload/v1797560727/salon_2.jpg',
    'https://res.cloudinary.com/mrhsawpr/image/upload/v1797561025/salon_3.png',
    'https://res.cloudinary.com/mrhsawpr/image/upload/v1797560726/salon_4.jpg',
    'https://res.cloudinary.com/mrhsawpr/image/upload/v1797560709/salon_5.jpg',
    'https://res.cloudinary.com/mrhsawpr/image/upload/v1797560709/salon_6.jpg',
    'https://res.cloudinary.com/mrhsawpr/image/upload/v1797560708/salon_7.jpg',
    'https://res.cloudinary.com/mrhsawpr/image/upload/v1797560708/salon_8.jpg',
  ];

  static final List<SeedSalonSpec> salons = [
    // 4 Men's salons (Barber Shop + Men's Salon subtypes)
    SeedSalonSpec(
      id: 'seed_v1_biz_01',
      ownerId: 'seed_v1_owner_01',
      name: 'Royal Cuts',
      category: 'men',
      subtype: "Men's Salon",
      area: 'Gulberg III',
      address: '42-C Main Boulevard, Gulberg III, Lahore',
      lat: 31.5102,
      lng: 74.3441,
      phone: '042-35710101',
      hours: {'monFri': '10:00 AM – 10:00 PM', 'satSun': '11:00 AM – 11:00 PM'},
      policies: 'Please arrive 10 minutes before your scheduled slot.',
      staffNames: ['Hamza Ali', 'Saad Tariq', 'Bilal Raza', 'Usman Khalid'],
      resourceCount: 5,
      resourceType: 'chair',
      coverUrl: salonImageUrls[0],
      gallery: [salonImageUrls[0], salonImageUrls[1], salonImageUrls[2]],
      services: _mensSalonServices,
    ),
    SeedSalonSpec(
      id: 'seed_v1_biz_02',
      ownerId: 'seed_v1_owner_02',
      name: 'The Grooming Lounge',
      category: 'men',
      subtype: 'Barber Shop',
      area: 'Model Town',
      address: '18-B Link Road, Model Town, Lahore',
      lat: 31.4839,
      lng: 74.3257,
      phone: '042-35880202',
      hours: {'monFri': '10:00 AM – 10:30 PM', 'satSun': '10:00 AM – 11:00 PM'},
      policies: 'Walk-ins welcome subject to chair availability.',
      staffNames: ['Fahad Sheikh', 'Zain Abbas', 'Kamran Butt'],
      resourceCount: 4,
      resourceType: 'chair',
      coverUrl: salonImageUrls[1],
      gallery: [salonImageUrls[1], salonImageUrls[2], salonImageUrls[3]],
      services: _barberServices,
    ),
    SeedSalonSpec(
      id: 'seed_v1_biz_03',
      ownerId: 'seed_v1_owner_03',
      name: 'Lahore Blade & Beard',
      category: 'men',
      subtype: 'Barber Shop',
      area: 'Cavalry Ground',
      address: '91 Commercial Area, Cavalry Ground, Lahore',
      lat: 31.5008,
      lng: 74.3649,
      phone: '042-36670303',
      hours: {'monFri': '11:00 AM – 10:00 PM', 'satSun': '11:00 AM – 11:00 PM'},
      policies: 'Free reschedule up to 2 hours before appointment.',
      staffNames: ['Adnan Malik', 'Rizwan Qureshi', 'Danish Iqbal'],
      resourceCount: 4,
      resourceType: 'chair',
      coverUrl: salonImageUrls[2],
      gallery: [salonImageUrls[2], salonImageUrls[3]],
      services: _barberServices,
    ),
    SeedSalonSpec(
      id: 'seed_v1_biz_04',
      ownerId: 'seed_v1_owner_04',
      name: "Sartorial Men's Studio",
      category: 'men',
      subtype: "Men's Salon",
      area: 'DHA Phase 3',
      address: '104-Z Commercial, DHA Phase 3, Lahore',
      lat: 31.4721,
      lng: 74.3765,
      phone: '042-35690404',
      hours: {'monFri': '10:30 AM – 10:00 PM', 'satSun': '11:00 AM – 10:30 PM'},
      policies: 'Grooming packages require 24-hour advance booking.',
      staffNames: ['Taimoor Khan', 'Salman Javed', 'Hassan Nadeem', 'Waqas Aslam'],
      resourceCount: 5,
      resourceType: 'chair',
      coverUrl: salonImageUrls[3],
      gallery: [salonImageUrls[3], salonImageUrls[0]],
      services: _mensSalonServices,
    ),
    // 4 Women's salons
    SeedSalonSpec(
      id: 'seed_v1_biz_05',
      ownerId: 'seed_v1_owner_05',
      name: 'Velvet & Rose Studio',
      category: 'women',
      subtype: "Women's Salon",
      area: 'DHA Phase 5',
      address: '27-CCA Sector C, DHA Phase 5, Lahore',
      lat: 31.4631,
      lng: 74.4052,
      phone: '042-37180505',
      hours: {'monFri': '10:00 AM – 8:30 PM', 'satSun': '10:00 AM – 9:30 PM'},
      policies: 'Ladies-only studio. Bridal trials by appointment.',
      staffNames: ['Mahnoor Zafar', 'Hira Siddiqui', 'Ayesha Farooq', 'Sana Mir'],
      resourceCount: 6,
      resourceType: 'room',
      coverUrl: salonImageUrls[4],
      gallery: [salonImageUrls[4], salonImageUrls[5], salonImageUrls[6]],
      services: _womensSalonServices,
    ),
    SeedSalonSpec(
      id: 'seed_v1_biz_06',
      ownerId: 'seed_v1_owner_06',
      name: 'Saffron Bridal & Spa',
      category: 'women',
      subtype: 'Bridal & Beauty Studio',
      area: 'Bahria Town',
      address: '12 Jasmine Commercial, Bahria Town, Lahore',
      lat: 31.3679,
      lng: 74.1802,
      phone: '042-37860606',
      hours: {'monFri': '10:30 AM – 8:30 PM', 'satSun': '10:00 AM – 9:00 PM'},
      policies: '50% advance for bridal bookings.',
      staffNames: ['Nida Mansoor', 'Zoya Kamran', 'Mehwish Akhtar'],
      resourceCount: 5,
      resourceType: 'room',
      coverUrl: salonImageUrls[5],
      gallery: [salonImageUrls[5], salonImageUrls[6], salonImageUrls[7]],
      services: _womensSalonServices,
    ),
    SeedSalonSpec(
      id: 'seed_v1_biz_07',
      ownerId: 'seed_v1_owner_07',
      name: 'Noor Aesthetics & Hair',
      category: 'women',
      subtype: "Women's Salon",
      area: 'Garden Town',
      address: '55 Barkat Market, Garden Town, Lahore',
      lat: 31.5023,
      lng: 74.3204,
      phone: '042-35840707',
      hours: {'monFri': '10:00 AM – 8:00 PM', 'satSun': '11:00 AM – 9:00 PM'},
      policies: 'Consultation included with all hair color services.',
      staffNames: ['Amna Yousaf', 'Fatima Jamil', 'Rabia Sohail'],
      resourceCount: 4,
      resourceType: 'room',
      coverUrl: salonImageUrls[6],
      gallery: [salonImageUrls[6], salonImageUrls[7]],
      services: _womensSalonServices,
    ),
    SeedSalonSpec(
      id: 'seed_v1_biz_08',
      ownerId: 'seed_v1_owner_08',
      name: 'Marigold Beauty Bar',
      category: 'women',
      subtype: "Women's Salon",
      area: 'Wapda Town',
      address: '89-E1 Main Boulevard, Wapda Town, Lahore',
      lat: 31.4316,
      lng: 74.2654,
      phone: '042-35180808',
      hours: {'monFri': '10:00 AM – 8:30 PM', 'satSun': '10:00 AM – 9:00 PM'},
      policies: 'Arrive 10 minutes early for skin treatments.',
      staffNames: ['Kiran Shah', 'Maryam Nawazish', 'Nimra Tariq'],
      resourceCount: 4,
      resourceType: 'room',
      coverUrl: salonImageUrls[7],
      gallery: [salonImageUrls[7], salonImageUrls[4]],
      services: _womensSalonServices,
    ),
    // 2 Unisex salons
    SeedSalonSpec(
      id: 'seed_v1_biz_09',
      ownerId: 'seed_v1_owner_09',
      name: 'Aura Unisex Lounge',
      category: 'unisex',
      subtype: 'Unisex Salon',
      area: 'Johar Town',
      address: '14-G3 Boulevard, Johar Town, Lahore',
      lat: 31.4697,
      lng: 74.2728,
      phone: '042-35310909',
      hours: {'monFri': '10:00 AM – 10:00 PM', 'satSun': '11:00 AM – 10:30 PM'},
      policies: 'Separate private styling rooms available on request.',
      staffNames: ['Zeeshan Haider', 'Areeba Khan', 'Omer Farooq', 'Hina Aziz'],
      resourceCount: 6,
      resourceType: 'chair',
      coverUrl: salonImageUrls[0],
      gallery: [salonImageUrls[0], salonImageUrls[4], salonImageUrls[5]],
      services: _unisexSalonServices,
    ),
    SeedSalonSpec(
      id: 'seed_v1_biz_10',
      ownerId: 'seed_v1_owner_10',
      name: 'Loom & Lather Studio',
      category: 'unisex',
      subtype: 'Hair & Skin Lounge',
      area: 'Shadman',
      address: '7-A Shadman Market, Shadman, Lahore',
      lat: 31.5396,
      lng: 74.3315,
      phone: '042-37591010',
      hours: {'monFri': '10:00 AM – 9:30 PM', 'satSun': '11:00 AM – 10:00 PM'},
      policies: 'Hygiene-sealed toolkits used for every guest.',
      staffNames: ['Asadullah Baig', 'Sadia Pervez', 'Kashif Mehmood'],
      resourceCount: 4,
      resourceType: 'chair',
      coverUrl: salonImageUrls[5],
      gallery: [salonImageUrls[5], salonImageUrls[1]],
      services: _unisexSalonServices,
    ),
  ];

  static const List<SeedServiceSpec> _barberServices = [
    SeedServiceSpec('Classic Haircut', 'Hair', 900, 30, 80),
    SeedServiceSpec('Fade & Taper Cut', 'Hair', 1200, 35, 100),
    SeedServiceSpec('Beard Trim & Lineup', 'Beard', 600, 20, 60),
    SeedServiceSpec('Hot Towel Shave', 'Beard', 800, 25, 90),
    SeedServiceSpec('Charcoal Detox Facial', 'Facial & Skin', 1800, 40, 320),
    SeedServiceSpec('Head & Shoulder Massage', 'Nails & Spa', 1000, 25, 90),
  ];

  static const List<SeedServiceSpec> _mensSalonServices = [
    SeedServiceSpec('Executive Haircut', 'Hair', 1500, 35, 120),
    SeedServiceSpec('Haircut & Beard Combo', 'Hair', 2100, 50, 180),
    SeedServiceSpec('Beard Sculpt & Conditioning', 'Beard', 900, 25, 110),
    SeedServiceSpec('Keratin Hair Spa', 'Color & Treatment', 3200, 60, 650),
    SeedServiceSpec('Hydra Men Facial', 'Facial & Skin', 3500, 50, 700),
    SeedServiceSpec('Natural Grey Blending', 'Color & Treatment', 2200, 45, 450),
    SeedServiceSpec('Manicure & Hand Polish', 'Nails & Spa', 1200, 30, 150),
  ];

  static const List<SeedServiceSpec> _womensSalonServices = [
    SeedServiceSpec('Signature Haircut & Blowdry', 'Hair', 2500, 50, 200),
    SeedServiceSpec('Voluminous Blowdry', 'Hair', 1800, 35, 150),
    SeedServiceSpec('Balayage & Gloss', 'Color & Treatment', 14500, 150, 3800),
    SeedServiceSpec('Keratin Smoothing Treatment', 'Color & Treatment', 12000, 120, 3200),
    SeedServiceSpec('HydraGlow Facial', 'Facial & Skin', 4500, 60, 950),
    SeedServiceSpec('Party Makeup', 'Bridal & Makeup', 6500, 75, 1200),
    SeedServiceSpec('Signature Bridal Package', 'Bridal & Makeup', 35000, 180, 6500),
    SeedServiceSpec('Classic Mani-Pedi', 'Nails & Spa', 2800, 55, 400),
  ];

  static const List<SeedServiceSpec> _unisexSalonServices = [
    SeedServiceSpec('Precision Haircut', 'Hair', 1800, 40, 150),
    SeedServiceSpec('Blowdry & Styling', 'Hair', 1600, 35, 120),
    SeedServiceSpec('Root Touch-Up Color', 'Color & Treatment', 4200, 75, 1100),
    SeedServiceSpec('Deep Conditioning Mask', 'Color & Treatment', 2400, 40, 480),
    SeedServiceSpec('Vitamin C Brightening Facial', 'Facial & Skin', 3800, 55, 800),
    SeedServiceSpec('Relaxing Spa Pedicure', 'Nails & Spa', 2200, 45, 350),
  ];

  static const List<({String name, String phone})> customers = [
    (name: 'Ayesha Khan', phone: '0300-0100101'),
    (name: 'Bilal Ahmed', phone: '0300-0100102'),
    (name: 'Hina Raza', phone: '0300-0100103'),
    (name: 'Usman Tariq', phone: '0300-0100104'),
    (name: 'Mahnoor Malik', phone: '0300-0100105'),
    (name: 'Faisal Mahmood', phone: '0300-0100106'),
    (name: 'Sana Siddiqui', phone: '0300-0100107'),
    (name: 'Zain Abbas', phone: '0300-0100108'),
    (name: 'Fatima Noor', phone: '0300-0100109'),
    (name: 'Kamran Sheikh', phone: '0300-0100110'),
    (name: 'Areeba Farooq', phone: '0300-0100111'),
    (name: 'Hamza Javed', phone: '0300-0100112'),
    (name: 'Maryam Zafar', phone: '0300-0100113'),
    (name: 'Saad Qureshi', phone: '0300-0100114'),
    (name: 'Zoya Mansoor', phone: '0300-0100115'),
    (name: 'Adnan Butt', phone: '0300-0100116'),
    (name: 'Nimra Sohail', phone: '0300-0100117'),
    (name: 'Taimoor Aslam', phone: '0300-0100118'),
    (name: 'Rabia Iqbal', phone: '0300-0100119'),
    (name: 'Omer Nadeem', phone: '0300-0100120'),
  ];

  static const List<String> reviewComments = [
    'Clean setup, punctual staff, and exact pricing as listed.',
    'Very welcoming atmosphere and great attention to detail.',
    'Loved the haircut and quick check-in without waiting.',
    'Professional service and hygienic tools. Will visit again.',
    'Stylist listened carefully and delivered the exact look.',
  ];
}

class SeedSalonSpec {
  const SeedSalonSpec({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.category,
    required this.subtype,
    required this.area,
    required this.address,
    required this.lat,
    required this.lng,
    required this.phone,
    required this.hours,
    required this.policies,
    required this.staffNames,
    required this.resourceCount,
    required this.resourceType,
    required this.coverUrl,
    required this.gallery,
    required this.services,
  });

  final String id;
  final String ownerId;
  final String name;
  final String category;
  final String subtype;
  final String area;
  final String address;
  final double lat;
  final double lng;
  final String phone;
  final Map<String, String> hours;
  final String policies;
  final List<String> staffNames;
  final int resourceCount;
  final String resourceType;
  final String coverUrl;
  final List<String> gallery;
  final List<SeedServiceSpec> services;
}

class SeedServiceSpec {
  const SeedServiceSpec(
    this.name,
    this.category,
    this.price,
    this.durationMin,
    this.materialCost,
  );

  final String name;
  final String category;
  final int price;
  final int durationMin;
  final int materialCost;
}
