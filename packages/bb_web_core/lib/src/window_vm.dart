// Where the page is written nothing is measured: what is built is what shows.
typedef View = ({double top, double height, double content, double screen});

class Parts {
  Parts(this.rows, this.gaps, this.elements);
  final List<({double top, double height})> rows;
  final List<Object> gaps;
  final List<Object> elements;
  bool held(int index) => false;
}

Object? scrollerOf(Object? event) => null;
void afterFrame(void Function() run) {}
View? viewOf(Object scroller) => null;
Parts? partsOf(Object scroller, String mark) => null;
double heightSet(Object gap) => 0;
void setHeight(Object gap, double height) {}
void setTop(Object scroller, double top) {}

class SizeWatch {
  void watch(List<Object> elements, void Function() changed) {}
  void stop() {}
}
