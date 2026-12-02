-- Placeholder solution: replace with your own.
-- Parts can take a strict ByteString, Text or String (trailing newline stripped).
-- Parsing belongs in here; it is timed.
module Day1 (p1, p2) where

import qualified Data.ByteString.Char8 as BS

p1 :: BS.ByteString -> Int
p1 = length . BS.lines

p2 :: BS.ByteString -> Int
p2 = BS.foldl' (\acc c -> acc + fromEnum c) 0
