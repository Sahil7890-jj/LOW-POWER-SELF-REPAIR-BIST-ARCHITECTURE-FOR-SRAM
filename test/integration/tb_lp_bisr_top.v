`timescale 1ns/1ps
module tb_lp_bisr_top;
  reg clk=0,rst=1,start=0,user_en=0,user_we=0;
  reg [7:0] user_addr=0,user_wdata=0;
  wire ready,user_rvalid,user_error,busy,done,fault_seen,repaired,unrepairable,overflow,verify_failed;
  wire [7:0] user_rdata,tag0,tag1;
  wire [1:0] bad_spare,map_valid;
  wire [3:0] bank_en,idle,sleep;
  lp_bisr_top dut(.*);
  always #5 clk=~clk;
  integer mode=0,ops=0,i;
  // Model stuck bits in physical storage before synchronous reads.
  always @(negedge clk) begin
    if (mode>=1 && mode<=4) dut.u_ram.banks[0].u_bank.mem[5][0]=0;
    if (mode==2 || mode==3) dut.u_ram.banks[1].u_bank.mem[6][1]=1;
    if (mode==3) dut.u_ram.banks[2].u_bank.mem[12][2]=0;
    if (mode==4) dut.u_ram.banks[3].u_bank.mem[62][3]=1;
    if (mode==5 && dut.phase==6) dut.u_ram.banks[0].u_bank.mem[9][0]=0;
  end
  always @(posedge clk) if(!rst) begin
    if(!$onehot0(bank_en)) $fatal(1,"multiple banks");
    if(busy && dut.ram_en) ops=ops+1;
    if(busy && ready) $fatal(1,"host enabled during BIST");
  end
  task automatic boot(input integer m);
    begin
      @(negedge clk); #1; mode=m; start=1; ops=0;
      @(negedge clk); start=0;
      wait(done===1); #1;
      if(ops !== (m==3 ? 2560 : 5100)) $fatal(1,"operation count %0d",ops);
      if({ready,unrepairable,overflow,verify_failed} !==
         (m==3 ? 4'b0110 : m==5 ? 4'b0101 : 4'b1000)) $fatal(1,"status %0d",m);
      if(fault_seen !== (m!=0) || repaired !== (m==1||m==2||m==4)) $fatal(1,"fault status");
      if(map_valid !== (m==1 ? 1 : m==2||m==3 ? 3 : m==4 ? 2 : 0)) $fatal(1,"allocation");
      if(bad_spare !== (m==4 ? 2'b01 : 2'b00)) $fatal(1,"spare status");
      if(map_valid[0] && tag0!==(m==2||m==3 ? 70 : 5)) $fatal(1,"first tag");
      if(map_valid[1] && tag1!==5) $fatal(1,"second tag");
      $display("PASS boot mode=%0d ops=%0d map=%b bad=%b",m,ops,map_valid,bad_spare);
    end
  endtask
  task automatic sweep;
    begin
      for(i=0;i<254;i=i+1) begin
        @(negedge clk); user_en=1; user_we=1; user_addr=i; user_wdata=i^8'hAA;
        #1; if(i==5 && repaired && bank_en!==4'b1000) $fatal(1,"spare bank");
      end
      for(i=0;i<254;i=i+1) begin
        @(negedge clk); user_we=0; user_addr=i;
        @(posedge clk); #1;
        if(user_rvalid!==1 || user_rdata!==(user_addr^8'hAA)) $fatal(1,"read %0d",i);
      end
      for(i=254;i<256;i=i+1) begin
        @(negedge clk); user_addr=i; #1;
        if(bank_en!==0) $fatal(1,"reserved access");
        @(posedge clk); #1; if(user_error!==1 || user_rvalid!==0) $fatal(1,"reserved status");
      end
      @(negedge clk); user_en=0;
    end
  endtask
  initial begin
    repeat(3) @(negedge clk); rst=0;
    boot(0); sweep(); boot(1); sweep(); boot(2); sweep();
    boot(3); boot(4); sweep(); boot(5); boot(0); sweep();
    repeat(55) @(negedge clk);
    if(sleep!==15 || bank_en!==0) $fatal(1,"sleep");
    user_addr=5; user_en=1;
    @(posedge clk); #1;
    if(user_rvalid!==1 || user_rdata!==8'hAF || sleep[0]!==0) $fatal(1,"wake");
    $display("PASS integrated regression: 7 boots, 1270 host readbacks, sleep/wake");
    $finish;
  end
  initial #1000000 $fatal(1,"timeout");
endmodule
