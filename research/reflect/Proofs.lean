import Overlap
import EntropyExamples
import Winner
import Inspector
import Boundary
import Runner
import Retention
import Review
import Shortage
import Routine
import Revision
import Caller
import Lineage
import Synthesis

#print axioms Inquiry.choose_spec
#print axioms Inquiry.choose_shrinks
#print axioms Inquiry.choose_none_iff
#print axioms Lab.deduction
#print axioms Transform.separates_iff
#print axioms Lab.Discovery.minimum_size
#print axioms Lab.discovered_correct
#print axioms Transform.compress_minimal
#print axioms Transform.certify_iff
#print axioms Transform.certify_sound
#print axioms Transform.certify_priced
#print axioms Transform.metered_fst
#print axioms Transform.metered_step
#print axioms Transform.Summary.thenDo_assoc
#print axioms Transform.ledger_eq_iff
#print axioms Transform.no_shortage_iff
#print axioms Transform.timing_lost
#print axioms Lab.Revision.retained_iff
#print axioms Lab.Revision.reopened_iff
#print axioms Lab.Revision.refuted_iff
#print axioms Transform.History.unique_cheapest
#print axioms Transform.History.winner_correct
#print axioms Transform.History.encode_final
#print axioms Transform.History.summary_injective
#print axioms Transform.History.summarize_append
#print axioms Transform.History.records_necessary
#print axioms Transform.History.records_eq_iff
#print axioms Transform.History.profile_eq_iff
#print axioms Transform.History.closedWitness_sound
#print axioms Transform.History.closedWitness_none_iff
#print axioms Transform.History.closingProbe_iff
#print axioms Lab.checkHistory_sound
#print axioms Transform.Digit.source_digit
#print axioms Transform.Digit.certify_sound
#print axioms Transform.Digit.except_colon
#print axioms Lab.Lineage.survives
#print axioms Lab.Lineage.replay_eq
#print axioms Lab.Lineage.fold_sound
#print axioms Lab.Lineage.lost_pairing
#print axioms Lab.Lineage.padding
#print axioms Lab.Synthesis.selection
#print axioms Lab.Synthesis.lookup_correct
#print axioms Lab.Synthesis.append_law
#print axioms Lab.Synthesis.append_correct
#print axioms Lab.Synthesis.split_lookup
#print axioms Lab.Caller.events_iff
#print axioms Lab.Caller.arithmetic_safe
#print axioms Lab.Caller.call_boundary
#print axioms Lab.Caller.watch_fst
#print axioms Lab.Synthesis.grouping
#print axioms Lab.Synthesis.fits_training
#print axioms Lab.Synthesis.grouping_lost
#print axioms Lab.Lineage.specialize_sound
#print axioms Lab.Synthesis.fits_iff
#print axioms Lab.Synthesis.all_fits_correct
#print axioms Lab.Synthesis.uniquely_cheapest

#print axioms Transform.checked
#print axioms Transform.receipt_iff
#print axioms Transform.upper_probe

#print axioms Lab.Inspector.valid_saved
#print axioms Lab.Boundary.transfers_iff
#print axioms Lab.Boundary.unbounded_error
#print axioms Lab.Winner.direct_updates
#print axioms Lab.Winner.synth
#print axioms Lab.Winner.priced
#print axioms Lab.Winner.same_engine
#print axioms Transform.Fused.priced
#print axioms Lab.Information.mass_pos
#print axioms Lab.Information.residual_law
#print axioms Lab.Information.deterministic
#print axioms Lab.Information.recode
#print axioms Lab.Information.chain
#print axioms Lab.Information.split_loss
#print axioms Lab.Information.conditional_surprisal
#print axioms Lab.Information.budget
#print axioms Lab.Information.pair_entropy
#print axioms Lab.Information.pair_iff
#print axioms Lab.Information.all_samples_iff
#print axioms Lab.Information.round_trip
#print axioms Lab.Information.relabel_agrees
#print axioms Lab.Information.recoverable_iff
#print axioms Lab.Information.residual_same
#print axioms Lab.Information.residual_recode
#print axioms Lab.Information.safe_iff
#print axioms Lab.Information.canonical_iff
#print axioms Lab.EntropyExamples.meaning_entropy
#print axioms Lab.EntropyExamples.canonical_preserves
#print axioms Lab.EntropyExamples.no_loss
#print axioms Lab.EntropyExamples.transfer
#print axioms Lab.EntropyExamples.full_loss
#print axioms Lab.EntropyExamples.wrong_bit
#print axioms Lab.EntropyExamples.wrong_decoder
#print axioms Lab.EntropyExamples.compression_criterion
#print axioms Lab.EntropyExamples.rival_questions
#print axioms Lab.EntropyExamples.rare_loss
#print axioms Lab.EntropyExamples.loss_on_one_row
#print axioms Lab.Information.shortfall
#print axioms Lab.Information.closed_iff
#print axioms Lab.EntropyExamples.closed_compression
#print axioms Lab.Overlap.symmetry
#print axioms Lab.Overlap.redundant
#print axioms Lab.Overlap.drop_iff
#print axioms Lab.Overlap.key_closes
#print axioms Lab.Overlap.copy_control
#print axioms Lab.Overlap.interaction_control
#print axioms Lab.Overlap.common_iff
#print axioms Lab.Overlap.factorization_closes
