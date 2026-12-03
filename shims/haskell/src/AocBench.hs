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
-- >   , (2, partOne Day2.p1)                  -- part 2 not solved yet
-- >   , (3, parsed Day3.parse Day3.p1 Day3.p2)
-- >   ]
--
-- A part is a function from the input to any answer with 'Show' and 'NFData'.
-- The input can be a strict 'BS.ByteString', 'Text' or 'String': one trailing
-- newline is stripped and the conversion happens before timing. Answers are
-- fully evaluated ('force') inside the timed region.
--
-- With 'parsed', parts take the result of @parse@ instead. It is fully
-- evaluated before the parts are timed and shared by all their runs. Parse time
-- is reported separately and is not part of @solve_ns@. See the repository
-- README for the output protocol.
module AocBench
  ( aocMain
  , Day
  , parts
  , partOne
  , parsed
  , parsedOne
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

-- | Input types a part or parser can take. Conversion happens once, before timing.
class NFData i => Input i where
  fromBytes :: BS.ByteString -> i

instance Input BS.ByteString where
  fromBytes = id

instance Input Text where
  fromBytes = TE.decodeUtf8

instance Input [Char] where
  fromBytes = T.unpack . TE.decodeUtf8

-- | A registered day: runs its benchmarks on the given input.
newtype Day = Day (Config -> BS.ByteString -> IO Results)

-- | Parse stats, if the day has a parser, and each part's answer and stats.
data Results = Results (Maybe Stats) [(String, Stats)]

-- | Both parts of a day.
parts
  :: (Input i, NFData a, Show a, Typeable a, Input j, NFData b, Show b, Typeable b)
  => (i -> a) -> (j -> b) -> Day
parts p1 p2 = Day $ \cfg bytes -> do
  r1 <- rawPart cfg bytes p1
  r2 <- rawPart cfg bytes p2
  pure (Results Nothing [r1, r2])

-- | A day with only part 1 solved.
partOne :: (Input i, NFData a, Show a, Typeable a) => (i -> a) -> Day
partOne p1 = Day $ \cfg bytes -> Results Nothing . pure <$> rawPart cfg bytes p1

-- | Both parts of a day, taking the result of a parser.
parsed
  :: (Input i, NFData p, NFData a, Show a, Typeable a, NFData b, Show b, Typeable b)
  => (i -> p) -> (p -> a) -> (p -> b) -> Day
parsed parse p1 p2 = withParse parse $ \cfg input -> do
  r1 <- measure cfg (Bench input p1 render)
  r2 <- measure cfg (Bench input p2 render)
  pure [r1, r2]

-- | Like 'parsed', with only part 1 solved.
parsedOne :: (Input i, NFData p, NFData a, Show a, Typeable a) => (i -> p) -> (p -> a) -> Day
parsedOne parse p1 = withParse parse $ \cfg input -> pure <$> measure cfg (Bench input p1 render)

rawPart :: (Input i, NFData a, Show a, Typeable a) => Config -> BS.ByteString -> (i -> a) -> IO (String, Stats)
rawPart cfg bytes f = do
  input <- evaluate (force (fromBytes bytes))
  measure cfg (Bench input f render)

-- | Times the parser on its own, then parses once more (untimed) for the parts.
-- Parsed data is immutable, so every part run can share it.
withParse :: (Input i, NFData p) => (i -> p) -> (Config -> p -> IO [(String, Stats)]) -> Day
withParse parse timeParts = Day $ \cfg bytes -> do
  input <- evaluate (force (fromBytes bytes))
  (_, parseStats) <- measure cfg (Bench input parse (const ""))
  parsedInput <- evaluate (force (parse input))
  Results (Just parseStats) <$> timeParts cfg parsedInput

-- | Runs the day given on the command line: @aoc <day> [input-path]@.
aocMain :: [(Int, Day)] -> IO ()
aocMain days = do
  args <- getArgs
  day <- case args of
    (d : _) | Just n <- readMaybe d -> pure n
    _ -> failWith 2 "usage: aoc <day> [input-path]"
  Day run <- maybe (exitWith (ExitFailure exitUnimplemented)) pure (lookup day days)

  let path = case args of
        (_ : p : _) -> p
        _ -> "../../inputs/" ++ show day ++ ".txt"
  raw <- try (BS.readFile path) >>= either (readFailed path) pure
  let bytes = if not (BS.null raw) && BS.last raw == 10 then BS.init raw else raw

  cfg <- configFromEnv
  Results parseStats results <- run cfg bytes
  putStr (unlines (report parseStats results))
  where
    readFailed :: FilePath -> IOException -> IO a
    readFailed path e = failWith 1 ("failed to read " ++ path ++ ": " ++ show e)

report :: Maybe Stats -> [(String, Stats)] -> [String]
report parseStats results =
  [line (part i) a | (i, (a, _)) <- numbered]
    ++ [line (part i ++ "_ns") (show (medianNs s)) | (i, (_, s)) <- numbered]
    ++ [line "solve_ns" (show (sum (map (medianNs . snd) results))) | length results == 2]
    ++ [line (part i ++ "_min_ns") (show (minNs s)) | (i, (_, s)) <- numbered]
    ++ [line (part i ++ "_runs") (show (runs s)) | (i, (_, s)) <- numbered]
    ++ maybe [] parseLines parseStats
  where
    numbered = zip [1 :: Int ..] results
    part i = "p" ++ show i
    line k v = k ++ ": " ++ v
    parseLines s =
      [ line "parse_ns" (show (medianNs s))
      , line "parse_min_ns" (show (minNs s))
      , line "parse_runs" (show (runs s))
      ]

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

-- | A function, its already evaluated argument, and how to print the answer.
data Bench = forall i a. NFData a => Bench i (i -> a) (a -> String)

-- NOINLINE keeps the loop out of user modules, where it could be optimised
-- with `f` known and `f input` floated out of it.
{-# NOINLINE measure #-}
measure :: Config -> Bench -> IO (String, Stats)
measure cfg (Bench input f display) = do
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
  pure (display answer, stats samples)

-- | Like 'show', but strings and text are printed without quotes.
render :: (Show a, Typeable a) => a -> String
render x = fromMaybe (show x) (cast x <|> (T.unpack <$> cast x))
