// Idiom probe. Self-contained. Not a reading of any sibling repository.
// std Iterator::max_by_key keeps the LAST element when keys tie.

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Ev {
    rank: u32,
    id: u32,
    payload: u32,
}

// Both observations must come from the SAME selected event.
// Check last-maximum independently against the input, including on reversal.
fn winner(xs: &[Ev]) -> Ev {
    let chosen = *xs.iter().max_by_key(|e| e.rank).unwrap();
    let top = xs.iter().map(|e| e.rank).max().unwrap();
    assert_eq!(Some(&chosen), xs.iter().rfind(|e| e.rank == top));
    chosen
}

fn main() {
    // Distinct payloads, tied ranks. Two orders.
    let fwd = [
        Ev {
            rank: 1,
            id: 1,
            payload: 10,
        },
        Ev {
            rank: 2,
            id: 2,
            payload: 20,
        },
        Ev {
            rank: 2,
            id: 3,
            payload: 30,
        },
    ];
    let rev = [
        Ev {
            rank: 2,
            id: 3,
            payload: 30,
        },
        Ev {
            rank: 2,
            id: 2,
            payload: 20,
        },
        Ev {
            rank: 1,
            id: 1,
            payload: 10,
        },
    ];
    let (a, b) = (winner(&fwd), winner(&rev));
    assert_eq!((a.id, b.id), (3, 2));
    println!("rank_fwd={} rank_rev={}", a.rank, b.rank);
    println!(
        "id_payload_fwd={:?} id_payload_rev={:?}",
        (a.id, a.payload),
        (b.id, b.payload)
    );

    // Generated histories: ranks in 0..3, length 4, one fixed LCG seed.
    let mut state: u64 = 0xC0FFEE;
    let mut rank_agree = 0u32;
    let mut ident_agree = 0u32;
    let mut tied = 0u32;
    let n = 64u32;
    for _ in 0..n {
        let mut hist = [Ev {
            rank: 0,
            id: 0,
            payload: 0,
        }; 4];
        for i in 0..4 {
            state = state.wrapping_mul(6364136223846793005).wrapping_add(1);
            let rank = ((state >> 33) as u32) % 3;
            let payload = 100 + i as u32;
            hist[i] = Ev {
                rank,
                id: i as u32,
                payload,
            };
        }
        let mut flipped = hist;
        flipped.reverse();
        let (a, b) = (winner(&hist), winner(&flipped));
        let ranks_eq = a.rank == b.rank;
        let ids_eq = (a.id, a.payload) == (b.id, b.payload);
        if ranks_eq {
            rank_agree += 1;
        }
        if ids_eq {
            ident_agree += 1;
        }
        let maxr = a.rank;
        let winners = hist.iter().filter(|e| e.rank == maxr).count();
        assert_eq!(ids_eq, winners == 1);
        if winners > 1 {
            tied += 1;
        }
    }
    println!("generated={n} rank_agree={rank_agree} ident_agree={ident_agree} tied_max={tied}");
    assert_eq!(rank_agree, n);
    assert!(tied > 0 && tied < n);
    assert_eq!(ident_agree, n - tied);
}
