/// Semantic tactile feedback events understood by [TactileFeedback] and its
/// haptic/audio drivers.
enum TactileEvent {
  /// No tactile feedback.
  none,

  /// Crisp detent tick (notches, step increments, selection changes).
  tick,

  /// Light physical tap (button press-down, card selection).
  tap,

  /// Decisive completion cue (payment confirmed, action succeeded).
  confirm,

  /// Soft muted bump (early-release cancel, boundary hit).
  thud,

  /// Distinct error cue (validation failure, declined action).
  error,
}
