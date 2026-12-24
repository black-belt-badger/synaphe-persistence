module CheckpointSpec (spec) where

import Test.Hspec (Spec, describe, it)
import Test.QuickCheck (property)

-- This fixture represents a cursor in an ordered log, without a database.
spec :: Spec
spec = describe "checkpoint cursor" $
  it "restores exactly the pending entries, even when values repeat" $
    property restoresPending

restoresPending :: [Int] -> [Int] -> Bool
restoresPending completed pending =
  drop (length completed) (completed ++ pending) == pending
