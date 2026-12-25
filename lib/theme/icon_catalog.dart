import 'package:flutter/material.dart';

class AppIconDef {
  final String key;
  final String label;
  final IconData icon;
  final Color fg;
  final Color bg;
  const AppIconDef(this.key, this.label, this.icon, this.fg, this.bg);
}

class IconCatalog {
  static const List<AppIconDef> categoryIcons = [
    // 餐饮饮食 (8)
    AppIconDef('ic:restaurant', '正餐/堂食', Icons.restaurant_rounded, Color(0xFFE86F51), Color(0xFFFDF0EC)),
    AppIconDef('ic:delivery_dining', '外卖', Icons.delivery_dining_rounded, Color(0xFFF08A4B), Color(0xFFFEF3EA)),
    AppIconDef('ic:local_cafe', '奶茶/咖啡', Icons.local_cafe_rounded, Color(0xFFB5653A), Color(0xFFF9EFEA)),
    AppIconDef('ic:bakery_dining', '零食/烘焙', Icons.bakery_dining_rounded, Color(0xFFE07A8C), Color(0xFFFDF0F3)),
    AppIconDef('ic:icecream', '甜品/雪糕', Icons.icecream_rounded, Color(0xFFE56B9B), Color(0xFFFDF0F6)),
    AppIconDef('ic:local_bar', '酒水/聚餐', Icons.local_bar_rounded, Color(0xFFC85A53), Color(0xFFFDEFEF)),
    AppIconDef('ic:eco', '水果/蔬菜', Icons.eco_rounded, Color(0xFF38A169), Color(0xFFECF8F1)),
    AppIconDef('ic:rice_bowl', '早餐/快餐', Icons.rice_bowl_rounded, Color(0xFFD98A2B), Color(0xFFFEF5E7)),
    // 购物消费 (8)
    AppIconDef('ic:shopping_bag', '网购/百货', Icons.shopping_bag_rounded, Color(0xFF4A90E2), Color(0xFFEBF3FC)),
    AppIconDef('ic:shopping_cart', '超市/日用', Icons.shopping_cart_rounded, Color(0xFF3B82C4), Color(0xFFEAF2FA)),
    AppIconDef('ic:checkroom', '服饰/穿搭', Icons.checkroom_rounded, Color(0xFF8E6CEF), Color(0xFFF3EFFD)),
    AppIconDef('ic:watch', '配饰/手表', Icons.watch_rounded, Color(0xFF6D6875), Color(0xFFF1F0F3)),
    AppIconDef('ic:devices', '数码/3C', Icons.devices_rounded, Color(0xFF546E7A), Color(0xFFECEFF1)),
    AppIconDef('ic:headphones', '耳机/影音', Icons.headphones_rounded, Color(0xFF4E6EF2), Color(0xFFEEF1FE)),
    AppIconDef('ic:spa', '美妆/护肤', Icons.spa_rounded, Color(0xFFD96CA6), Color(0xFFFDF0F7)),
    AppIconDef('ic:content_cut', '理发/个护', Icons.content_cut_rounded, Color(0xFF2B9EB3), Color(0xFFE8F6F8)),
    // 居家生活 (8)
    AppIconDef('ic:home', '房租/房贷', Icons.home_rounded, Color(0xFF149A7C), Color(0xFFE6F6F2)),
    AppIconDef('ic:bolt', '电费', Icons.bolt_rounded, Color(0xFFE5A024), Color(0xFFFEF7E6)),
    AppIconDef('ic:water_drop', '水费', Icons.water_drop_rounded, Color(0xFF2D9CDB), Color(0xFFEAF5FC)),
    AppIconDef('ic:local_fire', '燃气费', Icons.local_fire_department_rounded, Color(0xFFE85D4A), Color(0xFFFDEFEB)),
    AppIconDef('ic:wifi', '话费/宽带', Icons.wifi_rounded, Color(0xFF2B9EB3), Color(0xFFE8F6F8)),
    AppIconDef('ic:laundry', '洗衣/家政', Icons.local_laundry_service_rounded, Color(0xFF5B8DEF), Color(0xFFEEF3FE)),
    AppIconDef('ic:chair', '家具/家电', Icons.chair_rounded, Color(0xFFA47148), Color(0xFFF7F1EC)),
    AppIconDef('ic:build', '维修/五金', Icons.build_rounded, Color(0xFF6B7C77), Color(0xFFEFF3F2)),
    // 交通出行 (7)
    AppIconDef('ic:subway', '地铁/公交', Icons.directions_subway_rounded, Color(0xFF3F7CAC), Color(0xFFEBF2F8)),
    AppIconDef('ic:taxi', '打车/网约', Icons.local_taxi_rounded, Color(0xFFD98A2B), Color(0xFFFDF4E8)),
    AppIconDef('ic:train', '高铁/火车', Icons.train_rounded, Color(0xFF2E86AB), Color(0xFFEAF4F8)),
    AppIconDef('ic:flight', '机票/航空', Icons.flight_rounded, Color(0xFF3895D3), Color(0xFFEAF4FB)),
    AppIconDef('ic:gas', '加油/充电', Icons.local_gas_station_rounded, Color(0xFFE05A5A), Color(0xFFFDEEEE)),
    AppIconDef('ic:parking', '停车/过路', Icons.local_parking_rounded, Color(0xFF5C7AEA), Color(0xFFEDF1FD)),
    AppIconDef('ic:bike', '骑行/单车', Icons.pedal_bike_rounded, Color(0xFF2AA876), Color(0xFFE9F8F1)),
    // 休闲娱乐 (7)
    AppIconDef('ic:movie', '电影/演出', Icons.movie_rounded, Color(0xFF9B6CEB), Color(0xFFF4EFFD)),
    AppIconDef('ic:esports', '游戏/充值', Icons.sports_esports_rounded, Color(0xFF6C63FF), Color(0xFFF0EFFF)),
    AppIconDef('ic:luggage', '旅游/酒店', Icons.luggage_rounded, Color(0xFF20A4A4), Color(0xFFE8F7F7)),
    AppIconDef('ic:music', '音乐/会员', Icons.music_note_rounded, Color(0xFFE05A88), Color(0xFFFDEEF3)),
    AppIconDef('ic:fitness', '运动/健身', Icons.fitness_center_rounded, Color(0xFF2AA876), Color(0xFFE9F8F1)),
    AppIconDef('ic:camera', '摄影/爱好', Icons.camera_alt_rounded, Color(0xFF546E7A), Color(0xFFECEFF1)),
    AppIconDef('ic:celebration', '聚会/活动', Icons.celebration_rounded, Color(0xFFF08A4B), Color(0xFFFEF3EA)),
    // 医疗、学习与社交 (8)
    AppIconDef('ic:medical', '看病/挂号', Icons.medical_services_rounded, Color(0xFFE05A5A), Color(0xFFFDEEEE)),
    AppIconDef('ic:medication', '买药/保健', Icons.medication_rounded, Color(0xFFD9536F), Color(0xFFFDEEF2)),
    AppIconDef('ic:book', '书籍/学习', Icons.menu_book_rounded, Color(0xFF5C7AEA), Color(0xFFEDF1FD)),
    AppIconDef('ic:school', '考试/培训', Icons.school_rounded, Color(0xFF3B82C4), Color(0xFFEAF2FA)),
    AppIconDef('ic:pets', '宠物/猫粮', Icons.pets_rounded, Color(0xFFC97B4B), Color(0xFFFAF1EB)),
    AppIconDef('ic:gift', '礼物/人情', Icons.card_giftcard_rounded, Color(0xFFE46472), Color(0xFFFDEFF1)),
    AppIconDef('ic:favorite', '恋爱/纪念', Icons.favorite_rounded, Color(0xFFE85D75), Color(0xFFFDEFF2)),
    AppIconDef('ic:child', '亲子/母婴', Icons.child_care_rounded, Color(0xFFF2994A), Color(0xFFFEF4EB)),
    // 收入与财务 (6)
    AppIconDef('ic:work', '工资/薪资', Icons.work_rounded, Color(0xFF149A7C), Color(0xFFE6F6F2)),
    AppIconDef('ic:trending', '利息收入', Icons.trending_up_rounded, Color(0xFF16A34A), Color(0xFFEAF8EF)),
    AppIconDef('ic:savings', '理财收益', Icons.savings_rounded, Color(0xFFD9941E), Color(0xFFFEF6E6)),
    AppIconDef('ic:redeem', '红包/奖金', Icons.redeem_rounded, Color(0xFFE05252), Color(0xFFFDEEEE)),
    AppIconDef('ic:parttime', '兼职/副业', Icons.volunteer_activism_rounded, Color(0xFF2B9EB3), Color(0xFFE8F6F8)),
    AppIconDef('ic:yen', '报销/其他', Icons.currency_yen_rounded, Color(0xFF0D7A62), Color(0xFFE6F6F2)),
    // 5 个全新通用图标 (专供后续新建自定义分类选用)
    AppIconDef('ic:gen_sparkle', '闪耀/精选', Icons.auto_awesome_rounded, Color(0xFF149A7C), Color(0xFFE6F6F2)),
    AppIconDef('ic:gen_bookmark', '书签/专项', Icons.bookmark_rounded, Color(0xFF3B82C4), Color(0xFFEAF2FA)),
    AppIconDef('ic:gen_flag', '目标/计划', Icons.flag_rounded, Color(0xFFE87A3E), Color(0xFFFEF2EA)),
    AppIconDef('ic:gen_diamond', '品质/珍藏', Icons.diamond_rounded, Color(0xFF8E6CEF), Color(0xFFF3EFFD)),
    AppIconDef('ic:gen_widgets', '通用/自定义', Icons.widgets_rounded, Color(0xFF5E726D), Color(0xFFEFF3F2)),
  ];

  static const List<AppIconDef> accountIcons = [
    AppIconDef('acc:alipay', '余额宝/支付宝', Icons.account_balance_wallet_rounded, Color(0xFF1677FF), Color(0xFFE8F3FF)),
    AppIconDef('acc:wechat', '零钱通/微信', Icons.chat_bubble_rounded, Color(0xFF07C160), Color(0xFFE7F9EF)),
    AppIconDef('acc:bank', '储蓄卡/银行', Icons.account_balance_rounded, Color(0xFF149A7C), Color(0xFFE6F6F2)),
    AppIconDef('acc:credit', '信用卡', Icons.credit_card_rounded, Color(0xFFE05A5A), Color(0xFFFDEEEE)),
    AppIconDef('acc:cash', '现金', Icons.payments_rounded, Color(0xFFD98A2B), Color(0xFFFEF4E6)),
    AppIconDef('acc:invest', '股票/基金', Icons.show_chart_rounded, Color(0xFF7C5CE6), Color(0xFFF2EEFD)),
    AppIconDef('acc:piggy', '定期/存钱罐', Icons.savings_rounded, Color(0xFFE86F51), Color(0xFFFDF0EC)),
    AppIconDef('acc:card', '校园/公交卡', Icons.badge_rounded, Color(0xFF2B9EB3), Color(0xFFE8F6F8)),
    AppIconDef('acc:huabei', '花呗/白条', Icons.receipt_long_rounded, Color(0xFFD96CA6), Color(0xFFFDF0F7)),
    AppIconDef('acc:store', '购物/充值卡', Icons.storefront_rounded, Color(0xFFF08A4B), Color(0xFFFEF3EA)),
    AppIconDef('acc:shield', '公积金/医保', Icons.shield_rounded, Color(0xFF2E86AB), Color(0xFFEAF4F8)),
    AppIconDef('acc:fx', '外币账户', Icons.currency_exchange_rounded, Color(0xFF5C7AEA), Color(0xFFEDF1FD)),
    AppIconDef('acc:loan', '借出/应收', Icons.handshake_rounded, Color(0xFF2AA876), Color(0xFFE9F8F1)),
    AppIconDef('acc:other', '其他资产', Icons.monetization_on_rounded, Color(0xFF546E7A), Color(0xFFECEFF1)),
  ];

  static final Map<String, AppIconDef> _byKey = {
    for (final d in [...categoryIcons, ...accountIcons]) d.key: d,
  };

  static const Map<String, String> _legacyEmojiMap = {
    '🍜': 'ic:restaurant', '🛒': 'ic:shopping_bag', '⚡': 'ic:bolt',
    '🚇': 'ic:subway', '🎮': 'ic:movie', '💊': 'ic:medical',
    '📦': 'ic:gen_widgets', '💼': 'ic:work', '📈': 'ic:trending',
    '💰': 'ic:savings', '🎁': 'ic:gift', '🏷️': 'ic:gen_widgets',
    '🟦': 'acc:alipay', '🟩': 'acc:wechat', '🏦': 'acc:bank', '💳': 'acc:credit',
  };

  static AppIconDef resolve(String? rawKey, {bool isAccount = false}) {
    if (rawKey != null && _byKey.containsKey(rawKey)) return _byKey[rawKey]!;
    final mapped = _legacyEmojiMap[rawKey];
    if (mapped != null && _byKey.containsKey(mapped)) return _byKey[mapped]!;
    return isAccount ? accountIcons[2] : categoryIcons.last;
  }

  static String guessAccountIcon(String name, String type) {
    if (type == 'credit') return 'acc:credit';
    if (name.contains('余额宝') || name.contains('支付宝')) return 'acc:alipay';
    if (name.contains('零钱') || name.contains('微信')) return 'acc:wechat';
    if (name.contains('花呗') || name.contains('白条')) return 'acc:huabei';
    if (name.contains('现金')) return 'acc:cash';
    if (name.contains('基金') || name.contains('股票')) return 'acc:invest';
    return 'acc:bank';
  }
}

class AppIconBadge extends StatelessWidget {
  final String? iconKey;
  final bool isAccount;
  final double size;
  final IconData? overrideIcon;
  final Color? overrideFg;
  final Color? overrideBg;

  const AppIconBadge({
    super.key,
    this.iconKey,
    this.isAccount = false,
    this.size = 40,
    this.overrideIcon,
    this.overrideFg,
    this.overrideBg,
  });

  factory AppIconBadge.txSystem(String txType, {double size = 40}) {
    switch (txType) {
      case 'transfer':
        return AppIconBadge(size: size, overrideIcon: Icons.swap_horiz_rounded, overrideFg: const Color(0xFF2F6FD6), overrideBg: const Color(0xFFE9F2FF));
      case 'offset':
        return AppIconBadge(size: size, overrideIcon: Icons.reply_rounded, overrideFg: const Color(0xFFD98A2B), overrideBg: const Color(0xFFFFF4E5));
      case 'interest':
        return AppIconBadge(size: size, overrideIcon: Icons.trending_up_rounded, overrideFg: const Color(0xFF149A7C), overrideBg: const Color(0xFFE6F6F2));
      default:
        return AppIconBadge(size: size, overrideIcon: Icons.tune_rounded, overrideFg: const Color(0xFF6B7C77), overrideBg: const Color(0xFFEFF3F2));
    }
  }

  @override
  Widget build(BuildContext context) {
    final def = IconCatalog.resolve(iconKey, isAccount: isAccount);
    final baseBg = overrideBg ?? def.bg;
    final fg = overrideFg ?? def.fg;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color.lerp(baseBg, Colors.white, 0.42)!, baseBg],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.34),
        border: Border.all(color: Colors.white.withOpacity(0.85), width: 1),
        boxShadow: [BoxShadow(color: fg.withOpacity(0.10), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      alignment: Alignment.center,
      child: Icon(overrideIcon ?? def.icon, color: fg, size: size * 0.54),
    );
  }
}

class AppIconPickerGrid extends StatelessWidget {
  final List<AppIconDef> icons;
  final String selectedKey;
  final ValueChanged<String> onSelected;

  const AppIconPickerGrid({super.key, required this.icons, required this.selectedKey, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: icons.map((def) {
        final on = def.key == selectedKey;
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => onSelected(def.key),
          child: Container(
            width: 58,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: on ? def.bg : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: on ? def.fg : Colors.transparent, width: 1.6),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: def.bg, borderRadius: BorderRadius.circular(11)),
                  child: Icon(def.icon, color: def.fg, size: 19),
                ),
                const SizedBox(height: 3),
                Text(def.label, style: TextStyle(fontSize: 10, color: on ? def.fg : const Color(0xFF6B7C77)), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
