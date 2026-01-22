import gleam/int
import gleam/list
import gleam/string
import gleam/result
import gleam/dict
import gleam/io
import input.{input}
import simplifile
import argv

pub fn main() -> Nil {
  case argv.load().arguments {
    [file_path] -> {
      let s = simplifile.read(file_path)
      case s {
        Ok(s) -> {
          let init_state = ProgramState(0, make_ops(s), 0, dict.new(), [])
          let _ = parse(init_state)
          Nil
        }
        Error(_) -> panic as "Invalid file path"
      }
    }
    _ -> panic as "Invalid number of arguments!"
  }
}

fn make_ops(s: String) -> dict.Dict(Int, String) {
  list.range(0, string.length(s) - 1)
  |> list.zip(string.to_graphemes(s))
  |> dict.from_list()
}

type ProgramState {
  ProgramState(idx: Int, ops: dict.Dict(Int, String), pointer: Int, data: dict.Dict(Int, Int), input_buffer: List(String))
}

fn parse(state: ProgramState) {
  case dict.get(state.ops, state.idx) {
    Ok(s) -> {
      case s {
        ">" -> parse(ProgramState(..state, pointer: {state.pointer + 1} % 30_000, idx: state.idx + 1))
        "<" -> parse(ProgramState(..state, pointer: {state.pointer + 29_999} % 30_000, idx: state.idx + 1))
        "+" -> parse(inc(state, state.pointer))
        "-" -> parse(dec(state, state.pointer))
        "." -> parse(print(state))
        "," -> parse(read(state))
        "[" -> parse(handle_open_bracket(state))
        "]" -> parse(handle_close_bracket(state))
        _ -> parse(ProgramState(..state, idx: state.idx + 1))
      }
    }
    Error(_) -> Nil
  }
}

fn inc(state: ProgramState, idx: Int) -> ProgramState {
  let num = dict.get(state.data, idx)
  |> result.unwrap(0)
  let data = dict.insert(state.data, idx, {num + 1} % 256)
  ProgramState(..state, idx: state.idx + 1, data: data)
}

fn dec(state: ProgramState, idx: Int) -> ProgramState {
  let num = dict.get(state.data, idx)
  |> result.unwrap(0)
  let data = dict.insert(state.data, idx, {num + 255} % 256)
  ProgramState(..state, idx: state.idx + 1, data: data)
}

fn print(state: ProgramState) -> ProgramState {
  let num = dict.get(state.data, state.pointer) |> result.unwrap(0)
  case string.utf_codepoint(num) {
    Ok(codepoint) -> {
      let char_str = string.from_utf_codepoints([codepoint])
      io.print(char_str)
      ProgramState(..state, idx: state.idx + 1)
    }
    _ -> ProgramState(..state, idx: state.idx + 1)
  }
}

fn read(state: ProgramState) -> ProgramState {
  case state.input_buffer {
    [first, ..rest] -> {
      io.println(first)
      let num = ord(first)
      let d = dict.insert(state.data, state.pointer, num)
      ProgramState(..state, idx: state.idx + 1, data: d, input_buffer: rest)
    }
    [] -> {
      case input("") {
        Ok(line) -> {
          let chars = list.append(string.to_graphemes(line), ["\n"])
          read(ProgramState(..state, input_buffer: chars))
        }
        Error(_) -> {
          let d = dict.insert(state.data, state.pointer, 0)
          ProgramState(..state, idx: state.idx + 1, data: d)
        }
      }
    }
  }
}

fn ord(char: String) -> Int {
  char
  |> string.to_utf_codepoints
  |> list.first
  |> 
     fn(res) { 
       case res {
         Ok(cp) -> string.utf_codepoint_to_int(cp)
         Error(Nil) -> 0 
       }
     }
}

fn handle_open_bracket(state: ProgramState) {
  let val = dict.get(state.data, state.pointer) |> result.unwrap(0)
  case val {
    0 -> jump_forward(ProgramState(..state, idx: state.idx + 1), 1)
    _ -> ProgramState(..state, idx: state.idx + 1)
  }
}

fn handle_close_bracket(state: ProgramState) {
  let val = dict.get(state.data, state.pointer) |> result.unwrap(0)
  case val {
    0 -> ProgramState(..state, idx: state.idx + 1)
    _ -> jump_backward(ProgramState(..state, idx: state.idx - 1), 1)
  }
}

fn jump_forward(state: ProgramState, open: Int) {
  case open {
    0 -> state
    open -> {
      case dict.get(state.ops, state.idx) {
        Ok("]") -> {
          jump_forward(ProgramState(..state, idx: state.idx + 1), open - 1)
        }
        Ok("[") -> {
          jump_forward(ProgramState(..state, idx: state.idx + 1), open + 1)
        }
        Ok(_) -> {
          jump_forward(ProgramState(..state, idx: state.idx + 1), open)
        }
        _ -> state
      }
    }
  }
}

fn jump_backward(state: ProgramState, open: Int) {
  case dict.get(state.ops, state.idx) {
    Ok("[") -> {
      case open - 1 {
        0 -> state
        nd -> jump_backward(ProgramState(..state, idx: state.idx - 1), nd)
      }
    }
    Ok("]") -> {
      jump_backward(ProgramState(..state, idx: state.idx - 1), open + 1)
    }
    Ok(_) -> {
      jump_backward(ProgramState(..state, idx: state.idx - 1), open)
    }
    _ -> state
  }
}
