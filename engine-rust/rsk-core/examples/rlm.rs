use rsk_core::rules::{put, delete_len, Field};
fn main(){
  let m="\u{200F}";
  // Ka then space -> auto Sakin? Ka takes no Sakin; use Ga 10D12? test generic
  for (b,i) in [(m,"\u{10D00}"),(&format!("{m}\u{10D12}") as &str," "),(&format!("{m}\u{10D12}") as &str,"\n"),(&format!("{m}4+5") as &str,"=")] {
    let e=put(b,i,Field::Text); println!("{:?} + {:?} -> del {} ins {:?}",b,i,e.delete,e.insert);
  }
  println!("calc {:?}", rsk_core::calc::result(&format!("{m}4+5=")));
  println!("dl {}", delete_len(&format!("x\n{m}")));
}
