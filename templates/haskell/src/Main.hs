module Main (main) where

import AocBench
import qualified Day1

-- Add an entry per day. Use `partOne DayN.p1` while part 2 is unsolved.
main :: IO ()
main = aocMain
  [ (1, parts Day1.p1 Day1.p2)
  ]
