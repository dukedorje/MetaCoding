// Idiom probe. Self-contained. Not a reading of any sibling repository.
// std Iterator::max_by_key keeps the LAST element when keys tie.

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Ev {
    rank: u32,
    id: u32,
    payload: u32,
}

fn rank_only(xs: &[Ev]) -> Option<u32> {
    xs.iter().map(|e| e.rank).max()
}

fn identity_of_max_by_key(xs: &[Ev]) -> Option<(u32, u32)> {
    xs.iter().max_by_key(|e| e.rank).map(|e| (e.id, e.payload))
}

fn main() {
    // Distinct payloads, tied ranks. Two orders.
    let fwd = [
        Ev { rank: 1, id: 1, payload: 10 },
        Ev { rank: 2, id: 2, payload: 20 },
        Ev { rank: 2, id: 3, payload: 30 },
    ];
    let rev = [
        Ev { rank: 2, id: 3, payload: 30 },
        Ev { rank: 2, id: 2, payload: 20 },
        Ev { rank: 1, id: 1, payload: 10 },
    ];
    let r1 = rank_only(&fwd);
    let r2 = rank_only(&rev);
    let i1 = identity_of_max_by_key(&fwd);
    let i2 = identity_of_max_by_key(&rev);
    println!("rank_fwd={r1:?} rank_rev={r2:?} rank_agree={}", r1 == r2);
    println!("ident_fwd={i1:?} ident_rev={i2:?} ident_agree={}", i1 == i2);

    // Generated histories: ranks in 0..3, length 4, a few seeds via LCG.
    let mut state: u64 = 0xC0FFEE;
    let mut rank_agree = 0u32;
    let mut ident_agree = 0u32;
    let mut tied = 0u32;
    let n = 64u32;
    for _ in 0..n {
        let mut hist = [Ev { rank: 0, id: 0, payload: 0 }; 4];
        for i in 0..4 {
            state = state.wrapping_mul(6364136223846793005).wrapping_add(1);
            let rank = ((state >> 33) as u32) % 3;
            let payload = 100 + i as u32;
            hist[i] = Ev { rank, id: i as u32, payload };
        }
        let mut flipped = hist;
        flipped.reverse();
        let ranks_eq = rank_only(&hist) == rank_only(&flipped);
        let ids_eq = identity_of_max_by_key(&hist) == identity_of_max_by_key(&flipped);
        if ranks_eq { rank_agree += 1; }
        if ids_eq { ident_agree += 1; }
        let maxr = rank_only(&hist).unwrap();
        let winners = hist.iter().filter(|e| e.rank == maxr).count();
        if winners > 1 { tied += 1; }
    }
    println!("generated={n} rank_agree={rank_agree} ident_agree={ident_agree} tied_max={tied}");
    if r1 != r2 || i1 == i2 {
        eprintln!("hand witness did not separate rank from identity");
        std::process::exit(1);
    }
    if rank_agree != n || ident_agree == n {
        eprintln!("generated histories did not separate rank-only from identity");
        std::process::exit(1);
    }
}
