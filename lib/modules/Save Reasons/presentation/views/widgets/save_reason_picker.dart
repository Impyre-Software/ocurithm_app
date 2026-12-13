import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ocurithm/core/utils/colors.dart';
import 'package:ocurithm/core/utils/services_locator.dart';

import '../../../data/model/save_reason_model.dart';
import '../../../data/repos/save_reason_repo.dart';

/// The API accepts up to 10 reasons per save.
const int _maxReasons = 10;

/// The outcome of asking why a visit is being parked.
///
/// A null result from [promptForSaveReason] means the user backed out and nothing
/// should be saved; a result with empty [ids] means the clinic has no reasons
/// configured, so the save proceeds without one.
class SaveReasonPick {
  const SaveReasonPick(this.ids, [this.eyes = const {}]);

  /// Reason id → `right`, `left` or `both`, for the reasons that ask which eye.
  final Map<String, String> eyes;

  /// Every reason picked for this save (cycle 4 item 1: several can apply).
  final List<String> ids;
}

/// Asks the doctor to pick one or more save reasons before a draft save.
///
/// Fetches the catalog first so a clinic that has not configured any reasons is
/// never shown an empty sheet — it just saves, exactly as it did before.
Future<SaveReasonPick?> promptForSaveReason(BuildContext context) async {
  List<SaveReason> reasons;

  try {
    final result = await sl<SaveReasonRepo>().getAllSaveReasons();
    reasons = result.saveReasons ?? [];
  } catch (_) {
    // A catalog we cannot read must not stand between a doctor and their save.
    return const SaveReasonPick([]);
  }

  if (reasons.isEmpty) {
    return const SaveReasonPick([]);
  }

  if (!context.mounted) return null;

  final selected = await showModalBottomSheet<SaveReasonPick>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) => _SaveReasonSheet(reasons: reasons),
  );

  if (selected == null || selected.ids.isEmpty) return null;
  return selected;
}

class _SaveReasonSheet extends StatefulWidget {
  const _SaveReasonSheet({required this.reasons});

  final List<SaveReason> reasons;

  @override
  State<_SaveReasonSheet> createState() => _SaveReasonSheetState();
}

class _SaveReasonSheetState extends State<_SaveReasonSheet> {
  final List<String> _selected = [];
  final Map<String, String> _eyes = {};

  num get _addOns => widget.reasons
      .where((reason) => _selected.contains(reason.id))
      .fold<num>(0, (sum, reason) {
        final factor = reason.requiresEye &&
                reason.doublePriceForBothEyes &&
                _eyes[reason.id] == 'both'
            ? 2
            : 1;
        return sum + (reason.price ?? 0) * factor;
      });

  bool get _missingEye => widget.reasons.any((reason) =>
      _selected.contains(reason.id) &&
      reason.requiresEye &&
      !_eyes.containsKey(reason.id));

  void _toggle(SaveReason reason) {
    final id = reason.id;
    if (id == null) return;
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
        _eyes.remove(id);
      } else if (_selected.length < _maxReasons) {
        _selected.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(25),
          topRight: Radius.circular(25),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              'Why are you saving this visit?',
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).textTheme.titleLarge?.color,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              'Pick one or more reasons. A priced reason is added to the visit\'s bill once, however often you save.',
              style: TextStyle(fontSize: 13.sp, color: Colors.grey),
            ),
            SizedBox(height: 12.h),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: widget.reasons.length,
                separatorBuilder: (_, __) => SizedBox(height: 8.h),
                itemBuilder: (context, index) {
                  final reason = widget.reasons[index];
                  final isSelected = _selected.contains(reason.id);
                  final isFull = !isSelected && _selected.length >= _maxReasons;

                  return InkWell(
                    onTap: isFull ? null : () => _toggle(reason),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 12.w, vertical: 12.h),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? Colorz.primaryColor
                              : Theme.of(context)
                                  .dividerColor
                                  .withValues(alpha: 0.3),
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? Icons.check_box
                                : Icons.check_box_outline_blank,
                            color: isSelected
                                ? Colorz.primaryColor
                                : isFull
                                    ? Colors.grey.shade300
                                    : Colors.grey,
                            size: 20.sp,
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Text(
                              reason.name ?? 'N/A',
                              style: TextStyle(
                                fontSize: 15.sp,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context)
                                    .textTheme
                                    .bodyLarge
                                    ?.color,
                              ),
                            ),
                          ),
                          if (isSelected && reason.requiresEye) ...[
                            for (final eye in const ['right', 'left', 'both'])
                              Padding(
                                padding: EdgeInsets.only(right: 4.w),
                                child: ChoiceChip(
                                  label: Text(
                                    eye[0].toUpperCase() + eye.substring(1),
                                    style: TextStyle(fontSize: 11.sp),
                                  ),
                                  selected: _eyes[reason.id] == eye,
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) =>
                                      setState(() => _eyes[reason.id!] = eye),
                                ),
                              ),
                          ],
                          // A priced reason is added to the visit's bill once.
                          if ((reason.price ?? 0) > 0)
                            Text(
                              '+${reason.price} EGP${reason.requiresEye && reason.doublePriceForBothEyes ? ' / eye' : ''}',
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.orange.shade800,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _missingEye
                        ? 'Choose an eye for each marked reason'
                        : _selected.isEmpty
                            ? 'Choose at least one'
                            : '${_selected.length} selected',
                    style: TextStyle(fontSize: 13.sp, color: Colors.grey),
                  ),
                ),
                // No prices without `viewSaveReasonPrices` (cycle 7), so no total.
                if (widget.reasons.any((reason) => reason.price != null))
                  Text(
                    'Add-ons: $_addOns EGP',
                    style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colorz.primaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: _selected.isEmpty || _missingEye
                        ? null
                        : () => Navigator.pop(
                            context,
                            SaveReasonPick(List<String>.from(_selected),
                                Map<String, String>.from(_eyes))),
                    child: const Text(
                      'Save',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
