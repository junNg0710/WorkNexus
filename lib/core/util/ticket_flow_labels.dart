import 'package:flutter/painting.dart';

import '../../l10n/app_localizations.dart';
import '../domain/entities/provider_entity.dart';
import '../domain/entities/ticket.dart';
import '../domain/value_objects/ticket_flow.dart';
import '../theme/app_colors.dart';

/// The words and colours of a ticket's stages, the same in the chat, on the
/// boards and in a ticket's detail.

String ticketStepLabel(AppL10n l, TicketStep step) => switch (step) {
  TicketStep.notConfirmed => l.ticketStepNotConfirmed,
  TicketStep.confirmed => l.ticketStepConfirmed,
  TicketStep.resolved => l.ticketStepResolved,
  TicketStep.closed => l.ticketStepClosed,
  TicketStep.notStarted => l.ticketStepNotStarted,
  TicketStep.doing => l.ticketStepDoing,
  TicketStep.paused => l.ticketStepPaused,
  TicketStep.done => l.ticketStepDone,
  TicketStep.canceled => l.ticketStepCanceled,
  TicketStep.inReview => l.ticketStepInReview,
  TicketStep.approved => l.ticketStepApproved,
  TicketStep.merged => l.ticketStepMerged,
};

Color ticketToneColor(AppColors c, TicketTone tone) => switch (tone) {
  TicketTone.fresh => c.error,
  TicketTone.active => c.warning,
  TicketTone.paused => c.textSecondary,
  TicketTone.settled => c.success,
  TicketTone.quiet => c.textTertiary,
};

/// How a ZenTao bug was resolved, in the app's language; a server's own
/// resolution as it is. Null when it was not.
String? ticketResolutionLabel(AppL10n l, String? resolution) =>
    switch (resolution?.trim().toLowerCase()) {
      null || '' => null,
      'fixed' => l.taskDetailResolutionFixed,
      'bydesign' => l.taskDetailResolutionByDesign,
      'duplicate' => l.taskDetailResolutionDuplicate,
      'external' => l.taskDetailResolutionExternal,
      'notrepro' => l.taskDetailResolutionNotRepro,
      'willnotfix' => l.taskDetailResolutionWontFix,
      'postponed' => l.taskDetailResolutionPostponed,
      'tostory' => l.taskDetailResolutionToStory,
      _ => resolution?.trim(),
    };

/// The name of the stage [ticket] is at: the step's, or for a bug put down
/// without a fix how it was ("Won't fix").
String ticketStageLabel(AppL10n l, TicketFlow flow, Ticket ticket) {
  final step = flow.steps[flow.current];
  final resolution = switch (ticket.providerEntity) {
    ZenTaoBugEntity(:final resolution)
        when step == TicketStep.resolved && flow.tone == TicketTone.paused =>
      ticketResolutionLabel(l, resolution),
    _ => null,
  };
  return resolution ?? ticketStepLabel(l, step);
}
