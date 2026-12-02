{-# LANGUAGE BangPatterns #-}
{-# LANGUAGE ExistentialQuantification #-}
{-# LANGUAGE FlexibleInstances #-}
-- No let-floating or CSE in this module: otherwise GHC may compute `f input`
-- once and share it between iterations, and every later timed run measures nothing.
{-# OPTIONS_GHC -fno-full-laziness -fno-cse #-}

-- | Benchmark shim for AoC solutions written in Haskell.
--
-- > main :: IO ()
-- > main = aocMain
-- >   [ (1, parts Day1.p1 Day1.p2)
-- >   , (2, partOne Day2.p1)        -- part 2 not solved yet
-- >   ]
--
-- A part is a function from the input to any answer with 'Show' and 'NFData'.
-- The input can be a strict 'BS.ByteString', 'Text' or 'String': one trailing
-- newline is stripped and the conversion happens before timing. Answers are
-- fully evaluated ('force') inside the timed region. See the repository README
-- for the output protocol.
module AocBench
  ( aocMain
  , Day
  , parts
  , partOne
  , Input (..)
  , exitUnimplemented
  ) where

import Control.Applicative ((<|>))
import Control.DeepSeq (NFData, force)
import Control.Exception (IOException, evaluate, try)
import Control.Monad (when)
import qualified Data.ByteString as BS
import Data.List (sort)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import Data.Typeable (Typeable, cast)
import Data.Word (Word64)
import GHC.Clock (getMonotonicTimeNSec)
import System.Environment (getArgs, lookupEnv)
import System.Exit (ExitCode (..), exitWith)
import System.IO (hPutStrLn, stderr)
import Text.Read (readMaybe)

-- | Exit code telling the runner that the requested day isn't implemented.
exitUnimplemented :: Int
exitUnimplemented = 64

-- | Input types a part can take. Conversion happens once, before timing.
class NFData i => Input i where
  fromBytes :: BS.ByteString -> i

instance Input BS.ByteString where
  fromBytes = id

instance Input Text where
  fromBytes = TE.decodeUtf8

instance Input [Char] where
  fromBytes = T.unpack . TE.decodeUtf8

data Part = forall i a. (Input i, NFData a, Show a, Typeable a) => Part (i -> a)

-- | A registered day: part 1 and, once solved, part 2.
data Day = Day Part (Maybe Part)

-- | Both parts of a day.
parts
  :: (Input i, NFData a, Show a, Typeable a, Input j, NFData b, Show b, Typeable b)
  => (i -> a) -> (j -> b) -> Day
parts p1 p2 = Day (Part p1) (Just (Part p2))

-- | A day with only part 1 solved.
partOne :: (Input i, NFData a, Show a, Typeable a) => (i -> a) -> Day
partOne p1 = Day (Part p1) Nothing

-- | Runs the day given on the command line: @aoc <day> [input-path]@.
aocMain :: [(Int, Day)] -> IO ()
aocMain days = do
  args <- getArgs
  day <- case args of
    (d : _) | Just n <- readMaybe d -> pure n
    _ -> failWith 2 "usage: aoc <day> [input-path]"
  Day p1 p2 <- maybe (exitWith (ExitFailure exitUnimplemented)) pure (lookup day days)

  let path = case args of
        (_ : p : _) -> p
        _ -> "../../inputs/" ++ show day ++ ".txt"
  raw <- try (BS.readFile path) >>= either (readFailed path) pure
  let bytes = if not (BS.null raw) && BS.last raw == 10 then BS.init raw else raw

  cfg <- configFromEnv
  (a1, s1) <- measure cfg bytes p1
  r2 <- traverse (measure cfg bytes) p2

  let line k v = k ++ ": " ++ v
  putStr . unlines $ case r2 of
    Nothing ->
      [ line "p1" a1
      , line "p1_ns" (show (medianNs s1))
      , line "p1_min_ns" (show (minNs s1))
      , line "p1_runs" (show (runs s1))
      ]
    Just (a2, s2) ->
      [ line "p1" a1
      , line "p2" a2
      , line "p1_ns" (show (medianNs s1))
      , line "p2_ns" (show (medianNs s2))
      , line "solve_ns" (show (medianNs s1 + medianNs s2))
      , line "p1_min_ns" (show (minNs s1))
      , line "p2_min_ns" (show (minNs s2))
      , line "p1_runs" (show (runs s1))
      , line "p2_runs" (show (runs s2))
      ]
  where
    readFailed :: FilePath -> IOException -> IO a
    readFailed path e = failWith 1 ("failed to read " ++ path ++ ": " ++ show e)

failWith :: Int -> String -> IO a
failWith code msg = hPutStrLn stderr msg >> exitWith (ExitFailure code)

data Config = Config
  { warmupNs :: !Word64
  , budgetNs :: !Word64
  , maxRuns :: !Int
  }

configFromEnv :: IO Config
configFromEnv = do
  warmup <- var "AOC_BENCH_WARMUP_MS" 50
  budget <- var "AOC_BENCH_BUDGET_MS" 200
  maxR <- var "AOC_BENCH_MAX_RUNS" 1000
  pure Config
    { warmupNs = warmup * 1000000
    , budgetNs = budget * 1000000
    , maxRuns = max 1 (fromIntegral maxR)
    }
  where
    var :: String -> Word64 -> IO Word64
    var name def = fromMaybe def . (>>= readMaybe) <$> lookupEnv name

data Stats = Stats
  { medianNs :: !Word64
  , minNs :: !Word64
  , runs :: !Int
  }

stats :: [Word64] -> Stats
stats samples = Stats {medianNs = med, minNs = lowest, runs = n}
  where
    sorted = sort samples
    n = length sorted
    mid = n `div` 2
    lowest = case sorted of
      (x : _) -> x
      [] -> 0
    med
      | odd n = sorted !! mid
      | otherwise = (sorted !! (mid - 1) + sorted !! mid) `div` 2

-- NOINLINE keeps the loop out of user modules, where it could be optimised
-- with `f` known and `f input` floated out of it.
{-# NOINLINE measure #-}
measure :: Config -> BS.ByteString -> Part -> IO (String, Stats)
measure cfg bytes (Part f) = do
  input <- evaluate (force (fromBytes bytes))

  -- The first call doubles as warmup and provides the answer we print.
  warmupStart <- getMonotonicTimeNSec
  answer <- evaluate (force (f input))
  let warmup = do
        now <- getMonotonicTimeNSec
        when (now - warmupStart < warmupNs cfg) $ do
          _ <- evaluate (force (f input))
          warmup
  warmup

  benchStart <- getMonotonicTimeNSec
  let loop !n acc = do
        start <- getMonotonicTimeNSec
        _ <- evaluate (force (f input))
        end <- getMonotonicTimeNSec
        let !elapsed = end - start
            acc' = elapsed : acc
        now <- getMonotonicTimeNSec
        if n + 1 >= maxRuns cfg || now - benchStart >= budgetNs cfg
          then pure acc'
          else loop (n + 1) acc'
  samples <- loop (0 :: Int) []
  pure (render answer, stats samples)

-- | Like 'show', but strings and text are printed without quotes.
render :: (Show a, Typeable a) => a -> String
render x = fromMaybe (show x) (cast x <|> (T.unpack <$> cast x))
