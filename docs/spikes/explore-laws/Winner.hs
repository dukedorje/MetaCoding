{- cabal:
build-depends: base, QuickCheck, quickspec == 2.2.2
-}
-- Ranks are Word values drawn from {0,1,2,3}. No negatives.
-- zero, max, min, left projection. QuickSpec tests; it does not prove.
{-# LANGUAGE DeriveGeneric #-}
import Data.Proxy
import Data.Word
import GHC.Generics
import QuickSpec
import Test.QuickCheck

newtype Rank = Rank Word
  deriving (Eq, Ord, Show, Generic)

instance Arbitrary Rank where
  arbitrary = Rank <$> elements [0, 1, 2, 3]
  shrink (Rank n) = [Rank k | k <- [0, 1, 2, 3], k < n]

zero :: Rank
zero = Rank 0

mx, mn, left :: Rank -> Rank -> Rank
mx (Rank a) (Rank b) = Rank (max a b)
mn (Rank a) (Rank b) = Rank (min a b)
left x _ = x

main :: IO ()
main = quickSpec
  [ con "zero" zero
  , con "max" mx
  , con "min" mn
  , con "left" left
  , monoType (Proxy :: Proxy Rank)
  , withMaxTermSize 5
  ]
